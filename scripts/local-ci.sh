#!/usr/bin/env bash
# Runs the whole pipeline on one PC: Jenkins (8081), SonarQube (19000), a registry (5000) and Minikube.
# Needs a running Minikube profile "eventhub" and the container "sonar-local".
# Usage: local-ci.sh <kubeconfig of the Minikube profile>   Secrets stay in infra/ansible/secrets (not in Git).
set -euo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."
S=infra/ansible/secrets; mkdir -p $S
[ -f $S/jenkins_local ] || openssl rand -hex 12 > $S/jenkins_local

docker network inspect ci_default >/dev/null 2>&1 || docker network create ci_default >/dev/null
docker network connect --alias sonarqube ci_default sonar-local 2>/dev/null || true
docker rm -f registry registry-proxy jenkins >/dev/null 2>&1 || true
docker run -d --name registry --restart unless-stopped --network eventhub -p 127.0.0.1:5000:5000 -v registry_data:/var/lib/registry registry:2 >/dev/null
# Makes localhost:5000 inside the Minikube node lead to the same registry.
docker run -d --name registry-proxy --restart unless-stopped --network container:eventhub alpine/socat tcp-listen:5000,fork,reuseaddr tcp:registry:5000 >/dev/null

NODE=$(docker inspect -f '{{(index .NetworkSettings.Networks "eventhub").IPAddress}}' eventhub)
docker build -q -t eventhub-jenkins ci/jenkins >/dev/null
docker create --name jenkins --restart unless-stopped --network ci_default -p 127.0.0.1:8081:8080 --group-add 0 \
  -e JENKINS_ADMIN_PASSWORD="$(tr -d '\r\n' < $S/jenkins_local)" -e JENKINS_URL_PUBLIC=http://localhost:8081/ \
  -e SONAR_TOKEN="$(tr -d '\r\n' < $S/sonar_local_token)" -e GIT_REPO_URL=https://github.com/mashhad17/eventhub-devops.git \
  -e ECR_REGISTRY=localhost:5000 -e APP_HOST="$NODE" -e KUBECONFIG=/var/jenkins_home/kubeconfig \
  -v jenkins_eventhub:/var/jenkins_home -v /var/run/docker.sock:/var/run/docker.sock eventhub-jenkins >/dev/null
docker network connect eventhub jenkins
docker start jenkins >/dev/null
KUBECONFIG=$1 kubectl config view --minify --flatten | sed "s#server: .*#server: https://$NODE:8443#" \
  | docker exec -i jenkins sh -c 'umask 077; cat > /var/jenkins_home/kubeconfig'
for i in $(seq 1 40); do curl -fs http://localhost:8081/login >/dev/null 2>&1 && break; sleep 2; done
docker exec jenkins kubectl get nodes
