#!/usr/bin/env bash
# One command for the AWS servers.   Usage: AWS_PROFILE=<profile> bash infra/infra.sh plan|up|stop|start|down
# Runs Terraform and Ansible in a container with short-lived credentials from your AWS login.
set -euo pipefail
export MSYS_NO_PATHCONV=1
cd "$(dirname "$0")/.."
ACCOUNT=${EVENTHUB_ACCOUNT:-400658576053}
ROOT=$(pwd -W 2>/dev/null || pwd)
eval "$(aws configure export-credentials --format env | tr -d '\r')"
export TF_VAR_account_id=$ACCOUNT TF_VAR_admin_cidr=${ADMIN_CIDR:-$(curl -fsS https://checkip.amazonaws.com)/32}
docker build -q -t eventhub-tools infra/tools >/dev/null
exec docker run --rm -v "$ROOT:/project" -e AWS_ACCESS_KEY_ID -e AWS_SECRET_ACCESS_KEY -e AWS_SESSION_TOKEN \
  -e AWS_REGION=us-east-1 -e TF_VAR_account_id -e TF_VAR_admin_cidr -e AUTO_APPROVE eventhub-tools bash infra/run.sh "$@"
