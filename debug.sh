echo "=== 1. VERBOSE CURL & TLS HANDSHAKE ==="
kubectl run curl-debug --rm -it --restart=Never --image=curlimages/curl -- \
  -vI --max-time 10 https://two.observe.devopsnow.cloud/

echo "=== 2. TEST OTHER EXTERNAL HTTPS (ISOLATE DOMAIN VS ALL EGRESS) ==="
kubectl run curl-google --rm -it --restart=Never --image=curlimages/curl -- \
  -I -sS --max-time 10 https://www.google.com

echo "=== 3. CHECK CLUSTER PROXY ENV VARIABLES ==="
kubectl get pods -A -o jsonpath='{range .items[*]}{.metadata.namespace}{"\t"}{.metadata.name}{"\t"}{range .spec.containers[*]}{.env[?(@.name=="HTTPS_PROXY")].value}{" "}{.env[?(@.name=="https_proxy")].value}{end}{"\n"}{end}' | grep -E "http|https" || echo "No HTTPS_PROXY found on pods"

echo "=== 4. CHECK NETWORK POLICIES ==="
kubectl get networkpolicies -A

echo "=== 5. CHECK SERVICE MESH / ISTIO EGRESS ==="
kubectl get pods -A | grep -iE "istio|linkerd|cilium|calico"
kubectl get serviceentries -A 2>/dev/null || echo "No Istio ServiceEntries CRD"

echo "=== 6. CHECK NODE OUTBOUND IP & CLOUD PROVIDER ==="
kubectl get nodes -o wide


kubectl run curl-debug --rm -i --restart=Never --image=curlimages/curl -- \
  curl -vI --max-time 10 https://two.observe.devopsnow.cloud/


kubectl run curl-google --rm -i --restart=Never --image=curlimages/curl -- \
  curl -vI --max-time 10 https://www.google.com/


for app in $(kubectl get applications.argoproj.io -n devopsnow -o name); do
  kubectl patch "$app" -n devopsnow --type merge \
    -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{}}}'
done


for app in $(kubectl get applications.argoproj.io -n devopsnow -o name); do
  kubectl patch "$app" -n devopsnow --type merge \
    -p '{"operation":{"initiatedBy":{"username":"admin"},"sync":{}}}'
done

kubectl get applications.argoproj.io -n devopsnow \
  -o custom-columns='NAME:.metadata.name,SYNC:.status.sync.status,HEALTH:.status.health.status'


  helm upgrade --install remote-bootstrap-now remote-bootstrap \
  --repo https://registry.devopsnow.io/chartrepo/internal \
  --username 'robot$infosys-ro' \
  --password "$REGISTRY_PASSWORD" \
  -n devopsnow --create-namespace \
  --set devopsnow.repo.username=infosys-stackgen-ro \
  --set devopsnow.repo.password="$GIT_TOKEN" \
  --set devopsnow.application.sourceRepoURL=https://github.com/devopsnow-deployments/infosys.git \
  --set devopsnow.application.sourceRepoPath=remote/azure/southcentralus/infosys-stackgen/apps


for crd in applications.argoproj.io applicationsets.argoproj.io appprojects.argoproj.io; do
  kubectl get crd "$crd" -o yaml --show-managed-fields=false > "$crd.yaml"
  kubectl apply --server-side --force-conflicts -f "$crd.yaml"
done

curl -vI --max-time 15 https://registry.devopsnow.io/chartrepo/internal/index.yaml


NEW_PASSWORD='stackgen-onow@!'; kubectl -n devopsnow patch secret argocd-secret -p "{\"stringData\": {\"admin.password\": \"$(htpasswd -nbBC 10 '' "$NEW_PASSWORD" | tr -d ':\n')\", \"admin.passwordMtime\": \"$(date -u +%FT%TZ)\"}}"; unset NEW_PASSWORD

kubectl port-forward svc/remote-bootstrap-now-argocd-server -n devopsnow 8080:80


MSYS_NO_PATHCONV=1 bash -c '
echo “=== 1. ARGOCD APPLICATIONS STATUS ===”
kubectl get applications -A

echo “=== 2. COLLECTOR / AGENT PODS ACROSS CLUSTER ===”
kubectl get pods -A | grep -iE “collector|observe|agent|otel|alloy|promtail|fluent|vector|devopsnow”

echo “=== 3. NON-RUNNING PODS IN CLUSTER ===”
kubectl get pods -A --field-selector=status.phase!=Running,status.phase!=Succeeded

echo “=== 4. TEST FIREWALL TO OBSERVE ENDPOINT ===”
kubectl run curl-verify --rm --attach --restart=Never --image=curlimages/curl -- \
  -I -sS --max-time 10 https://two.observe.devopsnow.cloud/

export GIT_TOKEN=""
echo $GIT_TOKEN
kubectl patch secret <secret-name> -n devopsnow --type merge -p "{\"stringData\":{\"password\":\"$GIT_TOKEN\"}}"


kubectl delete pod -n infosys-stackgen dex-5c4b76d697-k7l6v dex-ddd6bdb8-2v86k setup-db-j4hkm stackgen-postgres-0 temporal-schema-b2nk9
