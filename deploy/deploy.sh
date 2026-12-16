#!/bin/bash
# Build calc, push it to ECR and roll it out on the k3s node through SSM.
# Runs in the OpsAgent pipeline with the environment's AWS role.
set -euo pipefail

REGION="${AWS_REGION:-${AWS_DEFAULT_REGION:-us-east-1}}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
REGISTRY="${ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"
SHA="${GITHUB_SHA:-$(git rev-parse HEAD)}"
IMAGE="${REGISTRY}/calc:${SHA}"

echo "== Build and push ${IMAGE}"
aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REGISTRY"
docker build -t "$IMAGE" -t "${REGISTRY}/calc:latest" .
docker push "$IMAGE"
docker push "${REGISTRY}/calc:latest"

echo "== Find the k3s node"
INSTANCE_ID="$(aws ec2 describe-instances --region "$REGION" \
  --filters Name=tag:Name,Values=calc-k3s Name=instance-state-name,Values=running \
  --query 'Reservations[0].Instances[0].InstanceId' --output text)"
[ -n "$INSTANCE_ID" ] && [ "$INSTANCE_ID" != "None" ] || { echo "No running calc-k3s instance" >&2; exit 1; }
PUBLIC_IP="$(aws ec2 describe-instances --region "$REGION" --instance-ids "$INSTANCE_ID" \
  --query 'Reservations[0].Instances[0].PublicIpAddress' --output text)"

echo "== Roll out on ${INSTANCE_ID}"
MANIFEST_B64="$(sed "s|__IMAGE__|${IMAGE}|" k8s/calc.yaml | base64 -w0)"
PARAMS="$(jq -nc --arg m "$MANIFEST_B64" '{commands: [
  "set -euo pipefail",
  "/usr/local/bin/calc-ecr-refresh",
  ("echo " + $m + " | base64 -d | /usr/local/bin/k3s kubectl apply -f -"),
  "/usr/local/bin/k3s kubectl -n calc rollout status deployment/calc --timeout=180s"
]}')"
CMD_ID="$(aws ssm send-command --region "$REGION" --instance-ids "$INSTANCE_ID" \
  --document-name AWS-RunShellScript --comment "calc deploy ${SHA:0:7}" \
  --parameters "$PARAMS" --query Command.CommandId --output text)"
echo "SSM command: ${CMD_ID}"
aws ssm wait command-executed --region "$REGION" --command-id "$CMD_ID" --instance-id "$INSTANCE_ID" || true
aws ssm get-command-invocation --region "$REGION" --command-id "$CMD_ID" --instance-id "$INSTANCE_ID" \
  --query '{Status:Status,Stdout:StandardOutputContent,Stderr:StandardErrorContent}' --output json > /tmp/calc-deploy.json
jq -r '.Stdout' /tmp/calc-deploy.json
jq -r '.Stderr' /tmp/calc-deploy.json >&2
[ "$(jq -r '.Status' /tmp/calc-deploy.json)" = "Success" ] || { echo "Rollout failed" >&2; exit 1; }

echo "== Verify http://${PUBLIC_IP}/"
for i in $(seq 1 20); do
  code="$(curl -s -o /dev/null -w '%{http_code}' "http://${PUBLIC_IP}/" || true)"
  [ "$code" = "200" ] && { echo "OK: http://${PUBLIC_IP}/ returned 200"; exit 0; }
  echo "Attempt $i: HTTP $code"; sleep 3
done
echo "http://${PUBLIC_IP}/ did not return 200" >&2
exit 1
