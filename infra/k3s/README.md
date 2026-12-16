# calc on k3s (single EC2 node)

Separate Terraform unit (state `calc/infra/k3s/terraform.tfstate` in `calc-tfstate-960410382237`).

- `calc-k3s`: t3.small Amazon Linux 2023 instance in the default VPC (us-east-1a), with an Elastic IP, running k3s (Traefik disabled).
- Ports: only 80 is open (calc `Service` of type LoadBalancer through k3s ServiceLB). No SSH and no Kubernetes API from outside. Use SSM Session Manager: `sudo k3s kubectl -n calc get pods`.
- `calc-ecr-refresh` (a systemd timer, every 6 h) keeps the `ecr` image pull secret in namespace `calc` fresh.
- `calc-k3s-deploy-prod`: the GitHub OIDC role for the OpsAgent pipeline (`.opsagent/deploy.yml`, branch `main`). It pushes to ECR `calc` and runs `deploy/deploy.sh`'s rollout on the node through SSM.

The manifest is `k8s/calc.yaml`. Deploys go through `.opsagent/deploy.yml`: `deploy/test.sh`, then `deploy/deploy.sh`.
