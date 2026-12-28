#!/usr/bin/env bash
# Runs inside the tools container; called by infra.sh.
set -euo pipefail
S=infra/ansible/secrets; mkdir -p $S
[ -f $S/id_ed25519 ] || ssh-keygen -q -t ed25519 -N '' -C eventhub-deployer -f $S/id_ed25519
tf() { terraform -chdir=infra/terraform "$@"; }
tf init -input=false >/dev/null
ids() { tf output -json instance_ids | python -c 'import json,sys; print(*json.load(sys.stdin))'; }
up() {
  tf apply -input=false -auto-approve
  mkdir -p ~/.ssh; install -m 600 $S/id_ed25519 ~/.ssh/id_ed25519   # Windows mounts have open permissions
  ANSIBLE_CONFIG=infra/ansible/ansible.cfg ansible-playbook -i infra/ansible/inventory.ini infra/ansible/site.yml
  tf output urls
}
case ${1:-} in
  plan)  tf plan -input=false ;;
  up)    up ;;
  stop)  aws ec2 stop-instances --instance-ids $(ids) --query 'StoppingInstances[].[InstanceId,CurrentState.Name]' --output text ;;
  start) aws ec2 start-instances --instance-ids $(ids) --query 'StartingInstances[].[InstanceId,CurrentState.Name]' --output text
         aws ec2 wait instance-running --instance-ids $(ids); up ;;   # the public addresses change after a stop
  down)  tf plan -destroy -input=false
         [ "${AUTO_APPROVE:-}" = yes ] || { echo 'Set AUTO_APPROVE=yes to really delete all of this.'; exit 1; }
         tf destroy -input=false -auto-approve ;;
  *)     echo 'Usage: infra.sh plan|up|stop|start|down'; exit 2 ;;
esac
