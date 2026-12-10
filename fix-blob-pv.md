# Fix the blob PV and PVC

The live PV `blob-pv-infosys-stackgen` points at `sginfosysstackgensa` / `sgstoragecontainer`. Git on `main` expects `pcsstgstackgen438287` / `stackgen`. A PV's storage source cannot be edited, so the PV and PVC have to be deleted and recreated by Argo.

The old account has no data, so there is nothing to migrate. The PV uses `Retain`, so deleting it does not delete any blobs.

Run these in order from a shell that has `kubectl` on the Infosys cluster and `az` on the subscription.

## 0. Set the variables

A new shell loses them. If `$PV` is empty, `kubectl get pv` lists every PV and prints blank values.

```bash
export NS=infosys-stackgen ARGO_NS=devopsnow
export PV=blob-pv-infosys-stackgen PVC=storage-infosys-stackgen
export SA=pcsstgstackgen438287 CONTAINER=stackgen
echo "PV=[$PV] NS=[$NS] SA=[$SA]"
```

Every value in the echo line must be filled in.

## 1. Open network access on the new account

Without this, the mount still fails with `AuthorizationFailure` after the swap. The account was `Default Deny` with no rule for AKS.

```bash
az storage account show -n $SA --query '{sharedKey:allowSharedKeyAccess, defaultAction:networkRuleSet.defaultAction, vnetRules:networkRuleSet.virtualNetworkRules[].virtualNetworkResourceId, privateEndpoints:privateEndpointConnections[].id}' -o json
az storage container show --account-name $SA -n $CONTAINER --auth-mode login -o table
```

What to do with the result:

| Result | Action |
| --- | --- |
| `sharedKey` is `false` | Account keys are blocked. Stop and tell StackGen |
| `defaultAction` is `Allow` | Network is open. Go to step 2 |
| `defaultAction` is `Deny` and both rule lists are empty | Add the AKS subnet (below) |
| Container show fails with `ContainerNotFound` | `az storage container create --account-name $SA -n $CONTAINER --auth-mode login` |

Add the AKS node subnet. Repeat for every node pool subnet.

```bash
az aks show -g <aks-rg> -n <aks-cluster> --query 'agentPoolProfiles[].{pool:name, subnet:vnetSubnetId}' -o table
az network vnet subnet show --ids <subnet-id> --query 'serviceEndpoints[].service' -o tsv
az network vnet subnet update --ids <subnet-id> --service-endpoints Microsoft.Storage <any services listed above>
az storage account network-rule add --account-name $SA --subnet <subnet-id>
```

`--service-endpoints` replaces the existing list, so include every service the previous command printed. The service endpoint route works only if the account is in the same region as AKS (`southcentralus`) or its paired region. Otherwise use a private endpoint for `$SA` `blob`, with the `privatelink.blob.core.windows.net` DNS zone linked to the AKS VNet.

Do not add the AKS public egress IP as an IP rule. Same-region traffic never reaches the firewall from a public IP.

## 2. Check the secret holds the new account

```bash
kubectl -n $NS get secret azure-storage-secret -o jsonpath='{.data.azurestorageaccountname}' | base64 -d; echo
```

It must print `pcsstgstackgen438287`. If it prints anything else, refresh the sealed-secrets app and check again:

```bash
kubectl -n $ARGO_NS annotate application stackgen-sealed-secret argocd.argoproj.io/refresh=hard --overwrite
kubectl -n $NS get sealedsecret azure-storage-secret -o jsonpath='{.status.conditions}' | jq
```

The SealedSecret condition must be `Synced` with status `True`. If the name is still wrong after a refresh, stop and tell StackGen.

## 3. Scale down, back up, and delete the PVC and PV

```bash
kubectl get pv $PV -o yaml > pv-backup.yaml
kubectl -n $NS get pvc $PVC -o yaml > pvc-backup.yaml

kubectl -n $NS get deploy,sts -o json \
  | jq -r --arg c "$PVC" '.items[] | select(any(.spec.template.spec.volumes[]?; .persistentVolumeClaim.claimName==$c)) | "\(.kind)/\(.metadata.name) \(.spec.replicas)"' \
  | tee blob-consumers.txt
awk '{print $1}' blob-consumers.txt | xargs -I{} kubectl -n $NS scale {} --replicas=0
```

Wait until no pod uses the claim. This must print nothing:

```bash
kubectl -n $NS get pods -o json | jq -r --arg c "$PVC" '.items[] | select(any(.spec.volumes[]?; .persistentVolumeClaim.claimName==$c)) | .metadata.name'
```

Then delete the PVC first and the PV second:

```bash
kubectl -n $NS delete pvc $PVC
kubectl delete pv $PV
```

Keep `blob-consumers.txt`. Step 5 needs it. Do not re-apply `pv-backup.yaml`, since it holds the old account.

## 4. Let Argo recreate them

```bash
kubectl -n $ARGO_NS annotate application infosys-stackgen argocd.argoproj.io/refresh=hard --overwrite
kubectl -n $ARGO_NS patch application infosys-stackgen --type merge \
  -p '{"operation":{"initiatedBy":{"username":"infosys-admin"},"sync":{"revision":"HEAD","prune":true}}}'
```

Argo usually recreates both within a few minutes. If the PVC is still missing after that, run the `patch` command again.

## 5. Check the new PV, then scale back up

```bash
kubectl get pv $PV -o jsonpath='account={.spec.csi.volumeAttributes.storageaccount}{"  container="}{.spec.csi.volumeAttributes.containerName}{"  status="}{.status.phase}{"\n"}'
kubectl -n $NS get pvc $PVC
```

Expected:

```
account=pcsstgstackgen438287  container=stackgen  status=Bound
```

The PVC must be `Bound` to `blob-pv-infosys-stackgen`. If the account is still `sginfosysstackgensa`, Argo has not synced `main` yet. Run step 4 again and check that the app is on the latest `main` commit.

Then scale the workloads back up. The app has no self-heal, so Argo does not restore the replica counts for you:

```bash
awk '{print $1, $2}' blob-consumers.txt | while read obj replicas; do kubectl -n $NS scale "$obj" --replicas="$replicas"; done
kubectl -n $NS get pods -w
```

## If a pod stays in ContainerCreating

```bash
POD=$(kubectl -n $NS get pods --field-selector=status.phase=Pending -o jsonpath='{.items[0].metadata.name}')
kubectl -n $NS describe pod $POD | sed -n '/Events:/,$p'
```

| Error text | Meaning | Action |
| --- | --- | --- |
| `AuthorizationFailure` | The node is still blocked by the storage firewall | Repeat step 1 and test from a node |
| `AuthenticationFailed` | The key in the secret does not match `pcsstgstackgen438287` | Stop and tell StackGen. The key needs resealing |
| `ContainerNotFound` | `stackgen` does not exist in the account | Create it (step 1) |
| `secret "azure-storage-secret" not found` | The sealed secret did not decrypt | Repeat step 2 |

Test the network from a node after changing firewall rules:

```bash
kubectl debug node/<node> -it --image=nicolaka/netshoot -- bash
curl -sS --max-time 15 "https://pcsstgstackgen438287.blob.core.windows.net/stackgen?restype=container&comp=list" | head -c 300; echo
```

`AuthorizationFailure` means the firewall still blocks the node. `ResourceNotFound` or `PublicAccessNotPermitted` means the network is open. Anonymous access is refused on purpose.

## What to send back

1. The echo line from step 0.
2. The `az storage account show` output from step 1.
3. The account name printed in step 2.
4. The PV line and PVC status from step 5.
5. For any pod still stuck, the `Events:` block above.

Do not paste storage keys or tokens.

kubectl get pv blob-pv-infosys-stackgen -o jsonpath=‘{.spec.csi.volumeAttributes}’
