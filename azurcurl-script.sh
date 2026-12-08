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
