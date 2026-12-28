#!/usr/bin/env bash
# Scans images, saves reports/trivy-<name>.txt and fails on fixable CRITICAL vulnerabilities.
set -euo pipefail
mkdir -p reports
trivy() { docker run --rm -v trivy-cache:/root/.cache -v /var/run/docker.sock:/var/run/docker.sock aquasec/trivy:latest "$@"; }
status=0
for image in "$@"; do
  name=$(basename "${image%:*}")
  trivy image -q --scanners vuln --ignore-unfixed --severity CRITICAL --exit-code 1 "$image" > "reports/trivy-$name.txt" || status=1
  cat "reports/trivy-$name.txt"
done
exit $status
