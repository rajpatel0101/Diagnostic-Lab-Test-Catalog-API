# Diagnostic Lab Test Catalog API - Set E

## Prerequisites

Linux or WSL2, Git, Python 3.12+, Docker with Compose, Terraform, kubectl, and kind or minikube.

## Quick local validation

```bash
cd /path/to/Set_E_lab_test_catalog
python3 -m compileall -q app tests
python3 -m unittest discover -s tests -v
python3 -m app.server
curl -i http://127.0.0.1:8080/healthz
curl -i http://127.0.0.1:8080/readyz
curl -i 'http://127.0.0.1:8080/api/tests?code=LAB-101'
```

Run the server in one terminal and the curl commands in another.

## Linux log analysis

The fixture format is `ISO8601 HTTP_STATUS METHOD URL duration_ms=N`.

```bash
cd /path/to/Set_E_lab_test_catalog
wc -l logs/access.log
awk '$2 >= 400 && $2 < 500 {n++} END {print n+0}' logs/access.log
awk '$2 >= 500 && $2 < 600 {n++} END {print n+0}' logs/access.log
awk '{route=$4; sub(/\?.*/, "", route); count[route]++} END {for (route in count) print count[route], route}' logs/access.log | sort -rn | head -n 3
bash scripts/analyze_logs.sh logs/access.log
bash scripts/analyze_logs.sh missing.log  # expected exit 1
```

Expected fixture result: 24 total requests, 4 HTTP 4xx, 2 HTTP 5xx, 8.33% 5xx rate. The top routes are `/healthz` (8), `/api/tests` (6), and `/readyz` (5).

## Docker and Compose

Generate the environment file first (see Terraform below), then:

```bash
docker build -t lab-test-catalog:local .
docker run --rm -d --name lab-test-catalog -p 127.0.0.1:8081:8080 --env-file generated/service.env lab-test-catalog:local
curl -i http://127.0.0.1:8081/healthz
curl -i http://127.0.0.1:8081/readyz
curl -i 'http://127.0.0.1:8081/api/tests?code=LAB-101'
docker ps
docker logs lab-test-catalog
docker rm -f lab-test-catalog

docker compose up --build -d
curl -i http://127.0.0.1:8080/healthz
docker compose ps
docker compose logs lab-test-catalog
docker compose down
```

Docker and Compose were not available in the supplied Windows shell, so these commands are documented and not claimed as executed.

## CI/CD

The workflow `.github/workflows/ci.yml` runs on push and pull request with `contents: read` only. It compiles Python, runs all unit tests, derives a 12-character commit image tag, and builds Docker only after tests pass. A failed test stops the job before the build step.

```bash
git add .
git commit -m "Complete Set E DevOps practical"
git push
```

## Terraform

Run commands from `infra/`:

```bash
cd infra
terraform fmt
terraform init
terraform validate
terraform plan -var-file=dev.tfvars.example
```

The local provider writes `generated/service.env` with `APP_NAME`, `APP_ENV`, `LOG_LEVEL`, `PORT`, and `FAIL_MODE`. `port` validates 1024-65535 and `fail_mode` validates 0 or 1. Never commit `*.tfstate`, `.terraform/`, or `generated/service.env`; all are in `.gitignore`.

Terraform was not available in the supplied Windows shell, so Terraform success is not claimed. The configuration is ready for a lab Linux/WSL host.

## Kubernetes

With Docker and a local cluster available:

```bash
kind create cluster --name set-e
docker build -t lab-test-catalog:local .
kind load docker-image lab-test-catalog:local --name set-e
kubectl apply -f k8s/
kubectl -n devops-assessment rollout status deployment/lab-test-catalog
kubectl -n devops-assessment get deploy,pods,service

kubectl -n devops-assessment port-forward service/lab-test-catalog 18080:80
# In a second terminal:
curl -i http://127.0.0.1:18080/healthz
curl -i http://127.0.0.1:18080/readyz
curl -i 'http://127.0.0.1:18080/api/tests?code=LAB-101'
```

Controlled bad rollout:

```bash
kubectl -n devops-assessment patch configmap lab-test-catalog-config \
  --type merge -p '{"data":{"FAIL_MODE":"1"}}'
kubectl -n devops-assessment rollout restart deployment/lab-test-catalog
kubectl -n devops-assessment rollout status deployment/lab-test-catalog
kubectl -n devops-assessment get deployment,pods
kubectl -n devops-assessment describe deployment lab-test-catalog
kubectl -n devops-assessment get pods -o wide
kubectl -n devops-assessment logs deployment/lab-test-catalog --tail=100
kubectl -n devops-assessment rollout undo deployment/lab-test-catalog
kubectl -n devops-assessment rollout status deployment/lab-test-catalog
kubectl -n devops-assessment patch configmap lab-test-catalog-config \
  --type merge -p '{"data":{"FAIL_MODE":"0"}}'
kubectl -n devops-assessment rollout restart deployment/lab-test-catalog
kubectl -n devops-assessment get pods
```

A readiness failure makes `/readyz` return 503 and removes Pods from Service endpoints; liveness remains based on `/healthz` and is not the direct cause. `rollout undo` restores the previous Deployment pod-template, and resetting the ConfigMap to `FAIL_MODE=0` restores readiness. The bad rollout and recovery were not executed because Docker, kind, kubectl, and Terraform are absent from the supplied host.

## Monitoring and recovery

- Fixture 5xx rate: 2/24 = 8.33%.
- Proposed exercise alert: page if 5xx > 10% for 5 minutes (with at least 20 requests), or warn at >5% for 10 minutes. This is intentionally stricter than the fixture baseline.
- Readiness failure: `/readyz` 503, rolling rollout may show unavailable/0 Ready pods while process remains live.
- Liveness failure: repeated `/healthz` failures cause kubelet restarts. `/readyz` can still succeed on a live process.

### Incident runbook

1. Confirm scope with `kubectl get deploy,pods -n devops-assessment`.
2. Test `/readyz` and `/healthz` through port-forward.
3. Check events and logs with `kubectl describe` and `kubectl logs`.
4. If a readiness regression is isolated to the latest rollout, run `kubectl rollout undo`.
5. Verify 2/2 Pods Ready and both health endpoints.
6. Restore config and deployment state carefully if any variable change caused the failure.

## Security checks

- Container and Pods run as UID/GID 1000, use `runAsNonRoot`, drop all Linux capabilities, disable privilege escalation, use a read-only root filesystem, and set RuntimeDefault seccomp.
- The repository excludes credentials and generated state; GitHub Actions has only `contents: read`, and no registry push or secret is used.

## Cleanup

```bash
docker compose down
kind delete cluster --name set-e
cd infra
rm -rf .terraform terraform.tfstate terraform.tfstate.backup ../generated/service.env
```
