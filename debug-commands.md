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
kubectl get application devopsnow-remote-applications -n devopsnow -o jsonpath='{.spec.source.path}{"\n"}'
```

Expect:

```
remote/azure/southcentralus/infosys-stackgen/apps
```

Check the root app's recursion and status too:

```bash
kubectl get application devopsnow-remote-applications -n devopsnow -o jsonpath='{.spec.source.path}{"\n"}{.spec.source.directory.recurse}{"\n"}{.status.sync.status}{"\n"}{.status.conditions}{"\n"}'
```

Outcomes:

- **The path is different.** Go to Case 1.
- **The command returns `NotFound`.** Go to Case 2.
- **The path matches, and Step 1 showed only the root app.** Go to Case 3.
- **The path matches, and the child Applications exist.** Go to Step 3.

## Case 1: The root app has the wrong path

The path is set to a folder that doesn't exist in the repo, such as `remote/azure/southcentralus/stackgen/apps`. Fix it:

```bash
kubectl patch application devopsnow-remote-applications -n devopsnow --type merge -p '{"spec":{"source":{"path":"remote/azure/southcentralus/infosys-stackgen/apps"}}}'
```

Trigger a sync:

```bash
kubectl patch application devopsnow-remote-applications -n devopsnow --type merge -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{}}}'
```

Wait a minute, then repeat Step 1.

## Case 2: The root app doesn't exist

`kubectl get application devopsnow-remote-applications` returns `NotFound`. The bootstrap Helm release never created it. Create it directly. It recurses into `apps/` because that folder holds `bootstrap/` and `stackgen/pvtsaas/` subfolders:

```bash
echo '{"apiVersion":"argoproj.io/v1alpha1","kind":"Application","metadata":{"name":"devopsnow-remote-applications","namespace":"devopsnow"},"spec":{"project":"default","source":{"repoURL":"https://github.com/devopsnow-deployments/infosys.git","targetRevision":"HEAD","path":"remote/azure/southcentralus/infosys-stackgen/apps","directory":{"recurse":true}},"destination":{"server":"https://kubernetes.default.svc","namespace":"devopsnow"},"syncPolicy":{"automated":{"prune":true,"selfHeal":true},"syncOptions":["CreateNamespace=true"]}}}' | kubectl apply -f -
```

Then repeat Step 1. The child Applications, including `devopsnow-agent`, should appear within a few minutes.

## Case 3: The root app exists, but no child apps appear

Step 1 showed only `devopsnow-remote-applications`, and the path is correct. The root app isn't generating child Applications. The usual cause is that it doesn't recurse into `apps/`. Check the `recurse` value from Step 2. If it's empty or `false`, turn recursion on:

```bash
kubectl patch application devopsnow-remote-applications -n devopsnow --type merge -p '{"spec":{"source":{"directory":{"recurse":true}}}}'
```

Trigger a sync:

```bash
kubectl patch application devopsnow-remote-applications -n devopsnow --type merge -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{}}}'
```

If `recurse` is already `true`, read the `conditions` output from Step 2. If `SYNC` is `Unknown`, ArgoCD can't read the repo or the path. Fix the message it reports, then repeat Step 1.

## Step 3: Check the agent pods

If `devopsnow-agent` is missing or unhealthy, check whether any agent pods are running:

```bash
kubectl get pods -n devopsnow | grep devopsnow-agent
```

Pods listed here and `Running` means the agent is up, even if the Application view looks wrong. If nothing is listed, the agent isn't deployed. Check the Application status:

```bash
kubectl get application devopsnow-agent -n devopsnow -o jsonpath='{.status.conditions}{"\n"}'
```

## Step 4: Fetch the sealed-secrets certificate

Run this only after every Application in Step 1 shows `Synced` and `Healthy`. Check again before you continue:

```bash
kubectl get applications.argoproj.io -n devopsnow -o custom-columns='NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status'
```

Then fetch the controller's public certificate. This needs `kubeseal` installed and your kubectl context pointing at the cluster:

```bash
kubeseal --fetch-cert --controller-name remote-bootstrap-now-sealedsecrets --controller-namespace devopsnow > infosys-stackgen-sealed-secrets-pub-new.pem
```

Confirm the file is a valid certificate and note its fingerprint:

```bash
openssl x509 -in infosys-stackgen-sealed-secrets-pub-new.pem -noout -dates -fingerprint -sha256
```

## Step 5: Send the certificate to the StackGen team

Send `infosys-stackgen-sealed-secrets-pub-new.pem` to the StackGen team, with the fingerprint from Step 4 so they can confirm they received the right file.
