# Wisecow on Kubernetes — AccuKnox DevOps Practical Assessment

Containerize the Wisecow Bash application, deploy it to Kubernetes, publish its Docker image with GitHub Actions to GHCR, and expose it through an NGINX Ingress with TLS for local testing.

> CI/CD success and local browser validation are separate. This README marks only checks already verified; complete the remaining HTTP/HTTPS tests and capture genuine screenshots on your own machine.

## Features

- Docker image with non-root UID/GID 10001.
- Kubernetes Deployment (2 replicas), ClusterIP Service, readiness/liveness probes, and resource requests/limits.
- NGINX Ingress for `wisecow.local`.
- GitHub Actions shell validation, Docker build, HTTP smoke test, and GHCR publishing (`latest` and `sha-<commit>`).
- Optional manual/automatic Kubernetes deployment workflow on a connected self-hosted runner.
- Local self-signed TLS instructions (testing only; not production trust).

## Architecture

```text
Git push -> GitHub Actions (validate/build/smoke test)
         -> GHCR image (latest + sha tag)
         -> Kubernetes Deployment (2 pods)
         -> ClusterIP Service :4499
         -> NGINX Ingress (wisecow.local) -> HTTP :80 / HTTPS :443
```

## Repository layout

| Path | Purpose |
|---|---|
| `Dockerfile`, `wisecow.sh` | Containerized Wisecow HTTP application |
| `k8s/namespace.yaml` | Namespace |
| `k8s/deployment.yaml` | Two replicas, security context, probes, resources |
| `k8s/service.yaml` | ClusterIP service on port 4499 |
| `k8s/ingress.yaml` | NGINX Ingress and TLS secret reference |
| `scripts/deploy-local.sh` | Deploy helper for standalone kubectl |
| `scripts/create-self-signed-tls.sh` | Bash/OpenSSL TLS helper |
| `.github/workflows/build-and-push.yml` | CI validation, image build, smoke test, GHCR push |
| `.github/workflows/deploy.yml` | Optional Kubernetes deployment workflow |

## Requirements

Docker Desktop, Minikube, Git, and a GitHub account. The commands below use Windows PowerShell/Command Prompt and `minikube kubectl --`, so a separate kubectl installation is not required for local cluster operations.

## 1. Run with Docker

From the repository root:

```bash
docker build -t wisecow:local .
docker run --rm -d --name wisecow -p 4499:4499 wisecow:local
docker logs wisecow
```

Open http://localhost:4499. Stop it with `docker stop wisecow`.

The image runs as UID/GID 10001. The Dockerfile normalizes the script line endings to avoid Windows CRLF startup errors.

## 2. CI and GHCR publishing

Open **GitHub → Actions → Build and publish Wisecow image**. On pushes to `main`, the workflow:
1. Runs `bash -n wisecow.sh`.
2. Builds the Docker image.
3. Starts the container and checks for a non-empty HTTP response.
4. Publishes `latest` and `sha-<full-commit-sha>` tags to `ghcr.io`.

It uses the repository-provided `GITHUB_TOKEN`; no Docker Hub password is required. For unauthenticated cluster pulls, make the GHCR package public; otherwise configure an imagePullSecret.

**Verified on 25 December 2026:** shell validation, Docker build, CI HTTP smoke test, GHCR publishing, and the Kubernetes deployment workflow passed. The deployment workflow ran on the configured self-hosted Windows runner. See [Actions](https://github.com/sindhupriya5e1/accuknox-wisecow-devops/actions).

## 3. Deploy to Minikube on Windows

Start Minikube and enable Ingress:

```powershell
minikube start --driver=docker
minikube status
minikube kubectl -- get nodes
minikube addons enable ingress
```

Apply the manifests:

```powershell
minikube kubectl -- apply -f k8s/namespace.yaml
minikube kubectl -- apply -f k8s/deployment.yaml
minikube kubectl -- apply -f k8s/service.yaml
minikube kubectl -- apply -f k8s/ingress.yaml
minikube kubectl -- -n wisecow rollout status deployment/wisecow
minikube kubectl -- -n wisecow get pods,svc,ingress
```

Expected: two pods with `1/1 Running`, service `wisecow` on `4499/TCP`, and Ingress host `wisecow.local`.

### If using a local image instead of GHCR

```powershell
minikube image build -t wisecow:local .
minikube kubectl -- -n wisecow set image deployment/wisecow wisecow=wisecow:local
minikube kubectl -- -n wisecow edit deployment wisecow
```

In the editor, change the container's `imagePullPolicy: Always` to `IfNotPresent`, save, and exit. Use `Always` for the GHCR image.

### Test the Service directly

```powershell
minikube kubectl -- -n wisecow port-forward svc/wisecow 4499:4499
```

Keep the terminal open and browse to http://localhost:4499.

## 4. Test the Ingress hostname

Get the current Ingress address:

```powershell
minikube kubectl -- -n wisecow get ingress
```

The local cluster previously reported `192.168.49.2`. Use the address currently shown by your cluster. Open **Notepad as Administrator**, open `C:\\Windows\\System32\\drivers\\etc\\hosts` (select **All Files**), and add this line if the current address is still `192.168.49.2`:

```text
192.168.49.2 wisecow.local
```

Save. In an Administrator Command Prompt:

```cmd
ipconfig /flushdns
ping wisecow.local
```

Then browse to http://wisecow.local. If it fails, inspect:

```powershell
minikube kubectl -- -n ingress-nginx get pods,svc
minikube kubectl -- -n wisecow describe ingress wisecow
minikube kubectl -- -n wisecow get endpoints wisecow
```

If Minikube explicitly asks for a tunnel, run `minikube tunnel` in a separate elevated terminal and follow the address it reports.

## 5. Configure HTTPS (local demonstration)

The Ingress expects a TLS secret named `wisecow-tls` in namespace `wisecow`. A self-signed certificate is only for local testing and causes a browser trust warning.

If OpenSSL is available in Git Bash, run from the repository root:

```bash
mkdir -p .tls
openssl req -x509 -nodes -days 30 -newkey rsa:2048 \
  -keyout .tls/tls.key -out .tls/tls.crt \
  -subj "/CN=wisecow.local" \
  -addext "subjectAltName=DNS:wisecow.local"
```

Then, from PowerShell in the repository root, create/update the secret and re-apply Ingress:

```powershell
minikube kubectl -- -n wisecow create secret tls wisecow-tls --cert=.tls/tls.crt --key=.tls/tls.key --dry-run=client -o yaml | minikube kubectl -- apply -f -
minikube kubectl -- apply -f k8s/ingress.yaml
minikube kubectl -- -n wisecow get secret wisecow-tls
```

Open https://wisecow.local. A self-signed certificate warning is expected. Production deployments should use a trusted certificate (for example, cert-manager with Let's Encrypt) and a domain you control.

**Never commit** `.tls/tls.key`, `.tls/tls.crt`, Kubernetes Secret manifests containing private keys, or credentials.

## 6. Optional Kubernetes continuous deployment

The **Deploy to Kubernetes** workflow supports:
- Manual run from **Actions → Deploy to Kubernetes → Run workflow**, with an image tag.
- Automatic deployment after a successful push build when repository variable `ENABLE_K8S_DEPLOY=true`.

The workflow uses a self-hosted runner labelled `self-hosted`, `windows`, `x64`, and `k8s`. That runner needs kubectl installed and configured for the target cluster. It applies manifests, updates the image, and waits for rollout completion. GitHub-hosted runners cannot access a Kubernetes cluster that exists only on your laptop. Do not expose your laptop's Kubernetes API publicly to enable this.

## 7. Troubleshooting

```powershell
minikube status
minikube kubectl -- get nodes
minikube kubectl -- -n wisecow get deploy,pods,svc,ingress
minikube kubectl -- -n wisecow describe deployment wisecow
minikube kubectl -- -n wisecow logs deployment/wisecow
minikube kubectl -- -n wisecow get endpoints wisecow
minikube kubectl -- -n ingress-nginx get pods,svc
```

- **ImagePullBackOff:** check GHCR visibility, image name/tag, or imagePullSecret.
- **Local image fails to start:** use `IfNotPresent` and confirm it exists with `minikube image ls`.
- **Hostname does not resolve:** check the hosts file entry against the current Ingress address; flush DNS in an Administrator terminal.
- **Ingress 404/502:** check controller pods, Ingress events, Service selector, and Service endpoints.
- **TLS secret missing:** verify `wisecow-tls` exists in namespace `wisecow` and certificate/key paths are correct.
- **Elevation required:** run Command Prompt or Notepad as Administrator.

## 8. Assessment evidence checklist

- [x] GitHub Actions shell validation and Docker image build.
- [x] CI HTTP smoke test.
- [x] GHCR image publishing.
- [x] Kubernetes deployment workflow passed on configured self-hosted runner.
- [x] Local Minikube: two Wisecow pods `1/1 Running`.
- [x] Local Service and Ingress resources created.
- [ ] Hostname resolves and application opens at http://wisecow.local.
- [ ] TLS secret created and application tested at https://wisecow.local.
- [ ] Capture genuine screenshots of Actions, GHCR package, pods/services/Ingress, and HTTP/HTTPS browser tests; store them in `screenshots/`.

Tick the remaining items only after testing them on your machine. Screenshots must be genuine evidence from your own environment; do not use mock images.

## Upstream attribution and license

The application is based on [nyrahul/wisecow](https://github.com/nyrahul/wisecow). This repository adds containerization, Kubernetes manifests, CI/CD, and Ingress/TLS setup. Retain upstream notices when redistributing or modifying the source. See [LICENSE](LICENSE) (Apache License 2.0).
