#!/bin/bash
# Build the image and smoke-test it locally (same check as the old deploy.yml).
set -euo pipefail
docker build -t calc:test .
docker rm -f calc-test >/dev/null 2>&1 || true
docker run -d --name calc-test -p 8080:80 calc:test
trap 'docker rm -f calc-test >/dev/null 2>&1 || true' EXIT
for i in $(seq 1 15); do
  if curl -fsS -o /dev/null http://localhost:8080/src/web-calculator.html; then
    echo "Smoke test OK"; exit 0
  fi
  sleep 1
done
docker logs calc-test
exit 1
