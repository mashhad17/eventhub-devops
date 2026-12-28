#!/usr/bin/env bash
# Scaling, self-healing and data persistence.   Usage: k8s-demo.sh scale|heal|persist
set -euo pipefail
k() { kubectl -n eventhub "$@"; }
pod() { k get pods -l app="$1" --field-selector=status.phase=Running -o jsonpath='{.items[0].metadata.name}'; }
events() { k exec deploy/backend -- wget -qO- http://127.0.0.1:3000/api/events; echo; }

case ${1:-} in
  scale)
    echo '$ kubectl -n eventhub scale deployment/backend --replicas=5'
    k scale deployment/backend --replicas=5
    k rollout status deployment/backend --timeout=90s
    k get pods -l app=backend -o wide ;;
  heal)
    p=$(pod backend)
    echo "--- Killing the process inside $p"
    k exec "$p" -- kill 1 || true
    sleep 5; k wait --for=condition=Ready pod/"$p" --timeout=60s; k get pods -l app=backend
    echo "--- Deleting $p"
    k delete pod "$p"; k rollout status deployment/backend --timeout=60s; k get pods -l app=backend ;;
  persist)
    echo '--- Events before:'; before=$(events); echo "$before"
    k delete pod "$(pod database)"
    k rollout status deployment/database --timeout=60s; k rollout status deployment/backend --timeout=60s
    echo '--- Events after the database pod was replaced:'; after=$(events); echo "$after"
    [[ $before == "$after" ]] && echo 'Same data: PASS' || { echo 'Data changed: FAIL'; exit 1; }
    k get pvc ;;
  *) echo "Usage: $0 scale|heal|persist"; exit 2 ;;
esac
