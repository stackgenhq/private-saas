# Verify the devopsnow-agent on the infosys-stackgen cluster

Run these from a machine with `kubectl` access to the cluster. They only read data, except the commands marked as fixes.

## Expected values

| Check | Expected |
| --- | --- |
| `devopsnow-agent` Application | `Synced` and `Healthy` |
| Root app source path | `remote/azure/southcentralus/infosys-stackgen/apps` |
| Agent pods in `devopsnow` | Running |

## Step 1: List the Applications

```bash
kubectl get applications.argoproj.io -n devopsnow
```

Expect `devopsnow-agent` with `Synced` and `Healthy`.

- **It is `Synced` and `Healthy`.** Go to Step 4.
- **It is missing, or not `Synced` and `Healthy`.** Go to Step 2.

## Step 2: Check the root app path

```bash
kubectl get application devopsnow-remote-applications -n devopsnow \
  -o jsonpath='{.spec.source.path}{"\n"}'
```

Expect:

```
remote/azure/southcentralus/infosys-stackgen/apps
```

Three outcomes are possible:

- **The path matches.** Go to Step 3.
- **The path is different.** Go to Case 1.
- **The command returns `NotFound`.** Go to Case 2.

## Case 1: The root app has the wrong path

The path is set to a folder that doesn't exist in the repo, such as `remote/azure/southcentralus/stackgen/apps`. Fix it:

```bash
kubectl patch application devopsnow-remote-applications -n devopsnow --type merge \
  -p '{"spec":{"source":{"path":"remote/azure/southcentralus/infosys-stackgen/apps"}}}'

kubectl patch application devopsnow-remote-applications -n devopsnow --type merge \
  -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{}}}'
```

Wait a minute, then repeat Step 1.

## Case 2: The root app doesn't exist

`kubectl get application devopsnow-remote-applications` returns `NotFound`. The bootstrap Helm release never created it. Create it directly. It recurses into `apps/` because that folder holds `bootstrap/` and `stackgen/pvtsaas/` subfolders:

```bash
kubectl apply -f - <<'EOF'
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: devopsnow-remote-applications
  namespace: devopsnow
spec:
  project: default
  source:
    repoURL: https://github.com/devopsnow-deployments/infosys.git
    targetRevision: HEAD
    path: remote/azure/southcentralus/infosys-stackgen/apps
    directory:
      recurse: true
  destination:
    server: https://kubernetes.default.svc
    namespace: devopsnow
  syncPolicy:
    automated:
      prune: true
      selfHeal: true
    syncOptions:
      - CreateNamespace=true
EOF
```

Then repeat Step 1. The child Applications, including `devopsnow-agent`, should appear within a few minutes.

## Step 3: Check the agent pods

If `devopsnow-agent` is missing or unhealthy, check whether any agent pods are running:

```bash
kubectl get pods -n devopsnow | grep devopsnow-agent
```

Pods listed here and `Running` means the agent is up, even if the Application view looks wrong. If nothing is listed, the agent isn't deployed. Check the Application status:

```bash
kubectl get application devopsnow-agent -n devopsnow \
  -o jsonpath='{.status.conditions}{"\n"}'
```

## Step 4: Fetch the sealed-secrets certificate

Run this only after every Application in Step 1 shows `Synced` and `Healthy`. Check again before you continue:

```bash
kubectl get applications.argoproj.io -n devopsnow \
  -o custom-columns='NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status'
```

Then fetch the controller's public certificate. This needs `kubeseal` installed and your kubectl context pointing at the cluster:

```bash
kubeseal --fetch-cert \
  --controller-name remote-bootstrap-now-sealedsecrets \
  --controller-namespace devopsnow \
  > infosys-stackgen-sealed-secrets-pub-new.pem
```

Confirm the file is a valid certificate and note its fingerprint:

```bash
openssl x509 -in infosys-stackgen-sealed-secrets-pub-new.pem -noout -dates -fingerprint -sha256
```

## Step 5: Send the certificate to the StackGen team

Send `infosys-stackgen-sealed-secrets-pub-new.pem` to the StackGen team, with the fingerprint from Step 4 so they can confirm they received the right file. It's a public certificate and safe to share.

The file name doesn't match the `**/*sealed-secrets-pub.pem` rule in `.gitignore`, so don't `git add` it.

The StackGen team then replaces the stored certificate and seals the secrets again. If the controller was reinstalled, its key pair changed. Secrets sealed with the old certificate can't be decrypted by the new controller. From the `pvtsaas` folder:

```bash
cp infosys-stackgen-sealed-secrets-pub-new.pem infosys-stackgen-sealed-secrets-pub.pem
./upload-cluster-config.sh --customer infosys
./configure.sh --customer infosys --seal
```

This uploads the new certificate to `pvtsaas/infosys/pubkey` in Secrets Manager and regenerates the SealedSecrets. Commit and push the regenerated `sealed-secrets/` files so ArgoCD picks them up.

## Notes

- Don't rerun `scripts.sh` or the bootstrap Helm command to fix this. They hide failures and can reset the root app to the wrong path.
- The Helm release still points at the old path. Fix it before the next upgrade, or Helm overwrites the root app.
