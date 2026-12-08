curl -s https://raw.githubusercontent.com/devopsnow-deployments/tools/main/scripts/remote-cluster-bootstrap.sh | bash -s \
 cluster_name=stackgen \
 cluster_type=remote \
 cluster_provider=azure \
 cluster_region=centraleastus \
 namespace=devopsnow \
 opsverse_repo_username=infosys-stackgen-ro \
 opsverse_repo_password=xxx \
 opsverse_registry_username=‘xxx’ \
 opsverse_registry_password=xxxxx \
 opsverse_application_sourceRepoURL=https://github.com/devopsnow-deployments/infosys.git


https://raw.githubusercontent.com/devopsnow-deployments/tools/main/scripts/remote-cluster-bootstrap.sh




bash -x ./remote-cluster-bootstrap.sh \
  cluster_name=stackgen \
  cluster_type=remote \
  cluster_provider=azure \
  cluster_region=centraleastus \
  namespace=devopsnow \
  opsverse_repo_username=infosys-stackgen-ro \
  opsverse_repo_password='xxx' \
  opsverse_registry_username='xxx' \
  opsverse_registry_password='xxxxx' \
  opsverse_application_sourceRepoURL=https://github.com/devopsnow-deployments/infosys.git
echo "exit=$?"


https://raw.githubusercontent.com/devopsnow-deployments/tools/main/scripts/application-crd.yaml


helm upgrade --install remote-bootstrap-now -n devopsnow --create-namespace remote-bootstrap \
  --repo https://registry.devopsnow.io/chartrepo/internal \
  --username "$OPSVERSE_REGISTRY_USERNAME" \
  --password "$OPSVERSE_REGISTRY_PASSWORD" \
  --set devopsnow.repo.username=infosys-stackgen-ro \
  --set devopsnow.repo.password="$OPSVERSE_REPO_PASSWORD" \
  --set devopsnow.application.sourceRepoURL=https://github.com/devopsnow-deployments/infosys.git \
  --set devopsnow.application.sourceRepoPath=remote/azure/centraleastus/stackgen/apps \
  --force-conflicts


  kubectl run curl-test --rm -it --restart=Never --image=curlimages/curl -- -I -sS --max-time 10 https://two.observe.devopsnow.cloud/

  kubeseal --fetch-cert \
  --controller-name remote-bootstrap-now-sealedsecrets \
  --controller-namespace devopsnow \
  > infosys-stackgen-sealed-secrets-pub.pem
