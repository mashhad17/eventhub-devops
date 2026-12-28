# EventHub: DevOps project

M Ashhad, FA23-BCS-044. A three-tier event management website (nginx, Node.js, PostgreSQL) that is
tested, scanned, deployed to Kubernetes and monitored automatically.

```
git push -> GitHub -> Jenkins: SonarQube -> build -> Trivy -> Playwright -> Amazon ECR -> Kubernetes
                   -> GitHub Actions: unit tests -> build -> Trivy -> Playwright
```

| Server (Terraform + Ansible) | Runs |
| --- | --- |
| app | Docker Compose (8080), Minikube (30080) |
| ci | Jenkins (8081), SonarQube (9000) |
| monitoring | Prometheus (9090), Grafana (3000), Alertmanager (9093) |

| Path | Purpose |
| --- | --- |
| `app/`, `tests/` | Website, API with unit tests, Playwright UI tests |
| `docker-compose.yml`, `k8s/` | The three tiers on Docker and on Kubernetes |
| `Jenkinsfile`, `ci/`, `.github/` | Pipelines and the CI server |
| `infra/` | Terraform, Ansible and `infra.sh` |
| `monitoring/` | Metrics, dashboards and alert rules |

## Run it

```bash
cp .env.example .env                 # set a password
docker compose up -d --build         # http://localhost:8080

export AWS_PROFILE=<profile>
bash infra/infra.sh up               # create or update the AWS servers
bash infra/infra.sh stop             # stop paying for compute; "start" brings everything back
AUTO_APPROVE=yes bash infra/infra.sh down   # delete everything
```
Only the website is public. SSH, Jenkins, SonarQube and the monitoring tools accept your address only.
