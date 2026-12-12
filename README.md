# Wisecow on Kubernetes

Containerised deployment of [Wisecow](https://github.com/nyrahul/wisecow) (Apache-2.0) with TLS and a GitHub Actions CI/CD pipeline.

## Layout

| Path | Purpose |
|---|---|
| `wisecow.sh` | Application source, unchanged from upstream |
| `Dockerfile` | Non-root Debian image, port 4499 |
| `k8s/` | Namespace, Deployment, Service, TLS Ingress |
| `.github/workflows/ci-cd.yml` | Test, push to GHCR, deploy |
| `scripts/system_health.sh` | Problem Statement 2: system health monitor |
| `scripts/app_health_checker.py` | Problem Statement 2: application health checker |
| `scripts/create-tls-secret.sh` | Self-signed certificate for the Ingress |

## Run locally

```bash
docker build -t wisecow .
docker run --rm -p 4499:4499 wisecow
curl http://localhost:4499
```

## Deploy on Minikube with TLS

After the first successful pipeline run, set the GHCR package to **public**
(GitHub profile > Packages > wisecow > Package settings), so the cluster can pull it.

```bash
minikube start
minikube addons enable ingress
kubectl -n ingress-nginx rollout status deployment/ingress-nginx-controller
./scripts/create-tls-secret.sh
kubectl apply -f k8s/
kubectl -n wisecow rollout status deployment/wisecow
```

In a second terminal:

```bash
kubectl -n ingress-nginx port-forward service/ingress-nginx-controller 8443:443
```

Then verify:

```bash
curl -k --resolve wisecow.local:8443:127.0.0.1 https://wisecow.local:8443
```

`-k` is needed because the certificate is self-signed.

## CI/CD

1. **test**: builds the image, deploys it to a temporary kind cluster and checks it responds.
2. **push**: on `main`, publishes `ghcr.io/<owner>/<repo>` tagged with the commit SHA and `latest`.
3. **deploy**: rolls the new SHA out to your cluster.

To enable **deploy**:

1. Repository > Settings > Actions > Runners > New self-hosted runner. Run the commands shown on the machine that runs Minikube.
2. Settings > Secrets and variables > Actions > Variables: add `ENABLE_DEPLOY` = `true`.
3. Push a commit, or run the workflow manually.

Security: a self-hosted runner on a public repository can be targeted through pull requests.
Under Settings > Actions > General, require approval for all outside collaborators, and remove the runner after the assessment.

## Health scripts

```bash
./scripts/system_health.sh
CPU_THRESHOLD=50 LOG_FILE=/tmp/health.log ./scripts/system_health.sh

python3 scripts/app_health_checker.py http://localhost:4499
python3 scripts/app_health_checker.py https://example.com --count 5 --interval 2 --log-file health.log
```

For the self-signed Ingress, map `wisecow.local` to `127.0.0.1` in `/etc/hosts`, keep the port-forward running, and use
`python3 scripts/app_health_checker.py https://wisecow.local:8443 --insecure`.
## Screenshots

### Pods running
![Pods running](Screenshot%202026-12-12%20145422.png)

### HTTPS working (TLS 1.3, HTTP 200)
![HTTPS working](Screenshot%202026-12-12%20145803.png)

### App running (cow)
![Cow 1](Screenshot%202026-12-12%20145701.png)
![Cow 2](Screenshot%202026-12-12%20145737.png)

### CI/CD pipeline (build, test and push passing)
![Pipeline](Screenshot%202026-12-12%20150134.png)
