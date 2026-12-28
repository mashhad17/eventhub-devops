#!/usr/bin/env bash
# Deploys one build to Kubernetes.   Usage: deploy-k8s.sh <registry> <tag>
# On an ECR registry it also refreshes the pull secret (ECR tokens last 12 hours).
set -euo pipefail
REGISTRY=$1 TAG=$2 NS=eventhub
cd "$(dirname "$0")/.."

kubectl create namespace $NS --dry-run=client -o yaml | kubectl apply -f -
if ! kubectl -n $NS get secret db-secret >/dev/null 2>&1; then
  kubectl -n $NS create secret generic db-secret --from-literal=POSTGRES_PASSWORD="$(openssl rand -hex 16)"
fi
if [[ $REGISTRY == *.dkr.ecr.*.amazonaws.com ]]; then
  region=$(cut -d. -f4 <<<"$REGISTRY")
  kubectl -n $NS create secret docker-registry ecr-creds --docker-server="$REGISTRY" --docker-username=AWS \
    --docker-password="$(aws ecr get-login-password --region "$region")" --dry-run=client -o yaml | kubectl apply -f -
fi

for f in k8s/*.yaml; do echo '---'; sed "s|__REGISTRY__|$REGISTRY|g; s|__TAG__|$TAG|g" "$f"; done | kubectl apply -f -

for d in database backend frontend metrics; do
  if ! kubectl -n $NS rollout status deployment/$d --timeout=150s; then
    kubectl -n $NS get pods; kubectl -n $NS describe pods -l app=$d | tail -25
    case $d in backend|frontend) kubectl -n $NS rollout undo deployment/$d || true;; esac
    exit 1
  fi
done
kubectl -n $NS get deployments,pods,services
