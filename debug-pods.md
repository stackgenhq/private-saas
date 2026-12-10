## Current state

| Pods | State | Cause |
| --- | --- | --- |
| 3 `appcd-*`, 3 `appcd-stackgen-guild-guild-*`, 2 `appcd-tf-module-service-*`, 3 `deployment-manager-*` | `ContainerCreating` | Cannot mount `blob-pv-infosys-stackgen`. Azure returns `AuthorizationFailure`. |
| 2 `appcd-stackgen-guild-mcp-gateway-*` | `Running`, `0/1` Ready | `/readyz` returns 503 until Guild answers. Guild is stuck on the same mount. |
| `setup-db-*` | `Completed` | Fine, not a failure |

Argo CD app `infosys-stackgen` is OutOfSync and Degraded. Argo reports that `spec.persistentvolumesource` on `blob-pv-infosys-stackgen` is immutable, so it cannot patch the PV.

Expected storage account, from git on `main`:

- Account: `pcsstgstackgen438287`
- Container: `stackgen`
- Secret: `azure-storage-secret` in `infosys-stackgen`, with the account name and key for `pcsstgstackgen438287`

Known blockers outside the cluster:

- The `pcsstgstackgen438287` firewall was `Default Deny`, with no VNet rule or private endpoint. The AKS node subnet had no `Microsoft.Storage` service endpoint.
- `cloud-ai.idemo-pcs.com` needs a DNS A record pointing at the nginx LoadBalancer IP. The Infosys admin team owns this.
- Observability: `devopsnow-agent` is running, and `observe.devopsnow.cloud` resolves. Metrics and logs still do not show up on two.observe.

## Setup

```bash
export NS=infosys-stackgen
export ARGO_NS=devopsnow
export PV=blob-pv-infosys-stackgen
export PVC=storage-infosys-stackgen
export SA=pcsstgstackgen438287
export CONTAINER=stackgen
```

## 1. Pod status

```bash
kubectl -n $NS get pods -o wide
kubectl -n $NS get pods | grep -vE 'Completed|1/1 +Running'
```

## 2. Which account the PV uses

```bash
kubectl get pv $PV -o jsonpath='account={.spec.csi.volumeAttributes.storageaccount}{"  container="}{.spec.csi.volumeAttributes.containerName}{"  status="}{.status.phase}{"\n"}'
```

Expected: `account=pcsstgstackgen438287  container=stackgen  status=Bound`

If it says `sginfosysstackgena` or anything else, the PV is wrong. Do not edit it. Kubernetes rejects changes to `spec.csi`. Send us the output before you delete anything.

## 3. Which account the secret holds (name only)

```bash
kubectl -n $NS get secret azure-storage-secret -o jsonpath='{.data.azurestorageaccountname}' | base64 -d; echo
kubectl -n $NS get sealedsecret azure-storage-secret -o jsonpath='{.status.conditions}' | jq
```

Expected: `pcsstgstackgen438287`, and the SealedSecret condition is `Synced` with status `True`.

## 4. PVC binding

```bash
kubectl -n $NS get pvc $PVC -o jsonpath='volume={.spec.volumeName}{"  phase="}{.status.phase}{"\n"}'
```

Expected: `volume=blob-pv-infosys-stackgen  phase=Bound`

## 4a. If the PVC does not match

Run this only if section 4 is wrong, and only after StackGen has confirmed the account in section 2.

| PVC state | Meaning | Steps |
| --- | --- | --- |
| `Pending` | No PV matches, or `blob-pv-infosys-stackgen` does not exist | 4a.4 |
| `Bound` to a different PV name | The PVC was bound to an older PV | 4a.2 to 4a.4 |
| `Lost` | The PV it was bound to was deleted | 4a.2 to 4a.4 |
| PV is `Released` and its account is correct | The PV still holds the old claim | 4a.5 |

**4a.1 Diagnose**

```bash
kubectl -n $NS get pvc $PVC -o wide
kubectl -n $NS describe pvc $PVC | sed -n '/Events:/,$p'
kubectl get pv $PV -o jsonpath='phase={.status.phase}{"  claimed-by="}{.spec.claimRef.namespace}/{.spec.claimRef.name}{"\n"}'
kubectl get pv | grep -i blob
```

**4a.2 Stop the pods that use the claim**

```bash
kubectl -n $NS get deploy,sts -o json \
  | jq -r --arg c "$PVC" '.items[] | select(any(.spec.template.spec.volumes[]?; .persistentVolumeClaim.claimName==$c)) | "\(.kind)/\(.metadata.name) \(.spec.replicas)"' \
  | tee blob-consumers.txt
awk '{print $1}' blob-consumers.txt | xargs -I{} kubectl -n $NS scale {} --replicas=0
```

`blob-consumers.txt` keeps the replica counts for step 4a.7.

**4a.3 Back up, then wait for the pods to stop**

```bash
kubectl -n $NS get pvc $PVC -o yaml > pvc-$PVC-backup.yaml
kubectl -n $NS get pods -o json | jq -r --arg c "$PVC" '.items[] | select(any(.spec.volumes[]?; .persistentVolumeClaim.claimName==$c)) | .metadata.name'
```

The second command must print nothing before you continue.

**4a.4 Delete the PVC. Delete the PV only if its account is wrong.**

```bash
kubectl -n $NS delete pvc $PVC
```

If the PV account is not `pcsstgstackgen438287`:

```bash
kubectl get pv $PV -o yaml > pv-$PV-backup.yaml
kubectl delete pv $PV
```

The PV uses `Retain`, so the blobs are not deleted. If the PV account is already correct, keep the PV.

**4a.5 Only if the PV is `Released` and its account is correct**

```bash
kubectl patch pv $PV --type json -p '[{"op":"remove","path":"/spec/claimRef"}]'
```

This frees the PV so the new PVC can bind to it.

**4a.6 Let Argo recreate the PVC (and the PV, if you deleted it)**

```bash
kubectl -n $ARGO_NS annotate application infosys-stackgen argocd.argoproj.io/refresh=hard --overwrite
kubectl -n $ARGO_NS patch application infosys-stackgen --type merge \
  -p '{"operation":{"initiatedBy":{"username":"infosys-admin"},"sync":{"revision":"HEAD","prune":true}}}'
kubectl -n $NS get pvc $PVC
kubectl get pv $PV -o jsonpath='account={.spec.csi.volumeAttributes.storageaccount}{"  phase="}{.status.phase}{"\n"}'
```

Expect `account=pcsstgstackgen438287` and the PVC `Bound`.

**4a.7 Scale the workloads back up**

```bash
awk '{print $1, $2}' blob-consumers.txt | while read obj replicas; do kubectl -n $NS scale "$obj" --replicas="$replicas"; done
kubectl -n $NS get pods -w
```

If the PVC is still `Pending` after the sync, send the output of 4a.1 and `kubectl describe pv $PV`. Do not keep deleting, since each retry can leave a new PV behind.

## 5. Mount error on a stuck pod

```bash
POD=$(kubectl -n $NS get pods --field-selector=status.phase=Pending -o jsonpath='{.items[0].metadata.name}')
kubectl -n $NS describe pod $POD | sed -n '/Events:/,$p'
```

Note the error text and the account name in it.

| Error text | Meaning |
| --- | --- |
| `AuthorizationFailure` | The node is blocked by the storage firewall (section 7) |
| `AuthenticationFailed` | The key in the secret does not match the account (section 3) |
| `ContainerNotFound` | `stackgen` does not exist in the account |
| `secret "azure-storage-secret" not found` | The sealed secret did not decrypt |
| `driver name blob.csi.azure.com not found` | Blob CSI driver is not enabled on AKS: `az aks update -g <rg> -n <cluster> --enable-blob-driver` |

## 6. Argo CD view

```bash
kubectl -n $ARGO_NS get application infosys-stackgen -o jsonpath='{.status.sync.status}{" / "}{.status.health.status}{"\n"}{.status.operationState.message}{"\n"}'
kubectl -n $ARGO_NS get application infosys-stackgen -o json \
  | jq -r '.status.resources[] | select(.kind=="PersistentVolume" or .kind=="PersistentVolumeClaim") | [.kind,.name,.status,(.health.message // "")] | @tsv'
```

## 7. Storage account network access (Azure, needs subscription access)

```bash
az storage account show -n $SA --query '{sharedKey:allowSharedKeyAccess, defaultAction:networkRuleSet.defaultAction, vnetRules:networkRuleSet.virtualNetworkRules[].virtualNetworkResourceId, privateEndpoints:privateEndpointConnections[].id}' -o json
az storage container show --account-name $SA -n $CONTAINER --auth-mode login -o table
az aks show -g <aks-rg> -n <aks-cluster> --query 'agentPoolProfiles[].{pool:name, subnet:vnetSubnetId}' -o table
az network vnet subnet show --ids <subnet-id> --query 'serviceEndpoints[].service' -o tsv
```

If `defaultAction` is `Deny` and both rule lists are empty, the AKS subnet needs one of these:

- A `Microsoft.Storage` service endpoint on the subnet, then `az storage account network-rule add -g <storage-rg> --account-name $SA --subnet <subnet-id>`. Use this only if the account is in the same region as AKS.
- A private endpoint for `pcsstgstackgen438287` `blob`, with the `privatelink.blob.core.windows.net` DNS zone linked to the AKS VNet.

Do not add the AKS public egress IP as an IP rule. Same-region traffic never reaches the firewall from a public IP.

After the change, test from a node:

```bash
kubectl debug node/<node> -it --image=nicolaka/netshoot -- bash
curl -sS --max-time 15 "https://pcsstgstackgen438287.blob.core.windows.net/stackgen?restype=container&comp=list" | head -c 300; echo
```

`AuthorizationFailure` means the firewall still blocks the node. `ResourceNotFound` or `PublicAccessNotPermitted` means the network is open. Anonymous access is refused on purpose.

## 8. Guild and mcp-gateway

```bash
kubectl -n $NS get pods | grep guild
kubectl -n $NS get endpoints | grep guild
kubectl -n $NS logs deploy/appcd-stackgen-guild-mcp-gateway --tail=100
kubectl -n $NS port-forward deploy/appcd-stackgen-guild-mcp-gateway 8080:8080 &
curl -s localhost:8080/readyz; echo
kill %1
```

If Guild pods are Ready and the gateway still returns 503, send us the gateway logs and the `/readyz` body.

## 9. Observability (two.observe)

```bash
kubectl -n devopsnow get application devopsnow-agent -o jsonpath='{.status.sync.status}{" / "}{.status.health.status}{"\n"}'
kubectl -n devopsnow logs deploy/devopsnow-vmagent --tail=300 | grep -iE 'error|401|403|x509|timeout|refused|no such host' | tail -20
kubectl -n devopsnow logs ds/devopsnow-agent-agent --tail=300 | grep -iE 'loki|error|401|429|x509|timeout|refused' | tail -20
```

What to look for:

- `401` means the basic-auth credentials are wrong.
- `x509: certificate signed by unknown authority` means a corporate proxy is intercepting TLS.
- `i/o timeout`, `connection refused` or `no such host` mean egress or DNS is blocked from the cluster.

Test egress from inside the cluster, because a laptop resolving the host does not prove the cluster can reach it:

```bash
kubectl -n devopsnow run obs-test --rm -it --restart=Never --image=nicolaka/netshoot -- bash
# inside the pod:
curl -sS -o /dev/null -w 'metrics %{http_code}\n' --max-time 15 https://metrics-two.observe.devopsnow.cloud/
curl -sS -o /dev/null -w 'logs %{http_code}\n' --max-time 15 https://logs-two.observe.devopsnow.cloud/
exit
```

Any HTTP code means the endpoint is reachable. A timeout or `000` means egress is blocked.

Also check the cluster label. `bootstrap/devopsnow-agent/values.yaml` on `main` sets `cluster_name` and `remoteWrite.label` to `remote-infosys-azure-southcentralus-infosys-stackgen`. Metrics and logs that arrived before the label change are still under `centralindia`. Search two.observe for both labels: `cluster=~".*infosys.*"`.

## 10. Domain

```bash
kubectl -n infosys-stackgen-nginx get svc -o wide
nslookup cloud-ai.idemo-pcs.com
kubectl -n $NS get certificate,certificaterequest,order,challenge
```

The nginx LoadBalancer `EXTERNAL-IP` must match what `cloud-ai.idemo-pcs.com` resolves to. The certificate cannot be issued until it does.

## Do not do yet

- Do not edit `blob-pv-infosys-stackgen` in place. Kubernetes rejects it.
- Do not delete the PV or PVC until the account check (section 2) is confirmed with StackGen. The PV uses `Retain`, so blobs are safe, but the pods will move to whatever account the new PV names.
- Do not paste storage keys, observability passwords or tokens into chat or tickets.

## What to send back

1. Output of sections 1 to 5 (pod list, PV account, secret account, PVC binding, one mount error). If the PVC does not match, also send the output of 4a.1.
2. Output of section 6 (Argo state and PV message).
3. Output of section 7 (firewall settings and subnet service endpoints).
4. Output of section 8 (gateway `/readyz`).
5. Output of section 9 (vmagent errors and the egress test codes).
6. Output of section 10 (DNS result and the LoadBalancer IP).


export NS=infosys-stackgen
export PV=blob-pv-infosys-stackgen
export PVC=storage-infosys-stackgen
export SA=pcsstgstackgen438287
export CONTAINER=stackgen
echo "PV=[$PV] NS=[$NS] PVC=[$PVC]"
kubectl get pv | grep -i blob

kubectl get pv blob-pv-infosys-stackgen -o jsonpath='account={.spec.csi.volumeAttributes.storageaccount}{"  container="}{.spec.csi.volumeAttributes.containerName}{"  status="}{.status.phase}{"\n"}'
