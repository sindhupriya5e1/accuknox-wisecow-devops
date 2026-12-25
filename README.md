# Wisecow on Kubernetes — AccuKnox DevOps Practical Assessment

A Bash-based Wisecow application packaged as a Docker image, validated and published to GitHub Container Registry (GHCR) with GitHub Actions, and deployed to Kubernetes behind an NGINX Ingress. The repository includes local HTTP and self-signed HTTPS test instructions.

> **Verification note:** GitHub workflow success does not by itself prove that the application is reachable from a browser on a developer's laptop. This README separates verified CI/cluster results from the remaining local browser and TLS checks.

## Project features

- Dockerized Wisecow HTTP application listening on port `4499`.
- Non-root container user (UID/GID `10001`).
- Kubernetes Deployment with two replicas, TCP readiness/liveness probes, and CPU/memory requests and limits.
- ClusterIP Service and NGINX Ingress for `wisecow.local`.
- GitHub Actions shell validation, Docker build, HTTP smoke test, and GHCR image publishing.
- Optional deployment workflow for a connected Windows self-hosted GitHub Actions runner.
- Local self-signed TLS certificate procedure for demonstration only.

## Architecture

```text
Push to main
    |
    v
GitHub Actions: shell validation -> Docker build -> HTTP smoke test
    |
    v
GHCR: latest and sha-<commit> image tags
    |
    v
Kubernetes Deployment (2 Wisecow pods)
    |
    v
ClusterIP Service :4499
    |
    v
NGINX Ingress: wisecow.local
    |                         |
 HTTP :80                 HTTPS :443
                         (wisecow-tls Secret)
```

## Repository structure

| File/folder | Purpose |
|---|---|
| `Dockerfile` | Builds the non-root Wisecow container image |
| `wisecow.sh` | Serves a fortune/cowsay response over HTTP |
| `k8s/namespace.yaml` | Creates namespace `wisecow` |
| `k8s/deployment.yaml` | Runs two application replicas with probes and resource limits |
| `k8s/service.yaml` | Exposes port `4499` internally |
| `k8s/ingress.yaml` | Routes `wisecow.local` through NGINX and references TLS Secret `wisecow-tls` |
| `scripts/deploy-local.sh` | Deploys using a configured standalone `kubectl` |
| `scripts/create-self-signed-tls.sh` | Creates a local certificate and TLS Secret using OpenSSL and standalone `kubectl` |
| `.github/workflows/build-and-push.yml` | CI validation, image build, smoke test, and GHCR publishing |
| `.github/workflows/deploy.yml` | Optional deployment to a cluster accessible by a self-hosted runner |

## Prerequisites

- Docker Desktop on Windows.
- Minikube configured with the Docker driver.
- Git.
- GitHub access to this repository.
- OpenSSL (only for generating the local self-signed certificate; Git Bash commonly provides it).

The local Kubernetes commands below use `minikube kubectl --`; you do not need to install a separate `kubectl` executable for these steps.

## 1. Build and run with Docker

Run from the repository root:

```bash
docker build -t wisecow:local .
docker run --rm -d --name wisecow -p 4499:4499 wisecow:local
docker logs wisecow
```

Open [http://localhost:4499](http://localhost:4499). Stop the container with:

```bash
docker stop wisecow
```

The Dockerfile installs the application dependencies, normalizes Windows CRLF line endings in the shell script, and runs the application as UID/GID `10001`.

## 2. Continuous integration and GHCR publishing

Open **GitHub → Actions → Build and publish Wisecow image**. On a push to `main`, the workflow:

1. Checks the Bash syntax using `bash -n wisecow.sh`.
2. Builds the Docker image.
3. Starts a test container and retries an HTTP request until it receives a non-empty response or times out.
4. Publishes `latest` and `sha-<full-commit-sha>` tags to `ghcr.io`.

The workflow authenticates to GHCR using the repository's `GITHUB_TOKEN` and `packages: write` permission. For a Kubernetes cluster to pull the image without credentials, the GHCR package must be public. If it is private, configure an imagePullSecret in the target namespace.

**Verified on 25 December 2026:** shell validation, Docker build, CI HTTP smoke test, GHCR publishing, and the configured Kubernetes deployment workflow passed. The deployment workflow uses the self-hosted Windows runner described below.

- [Repository](https://github.com/sindhupriya5e1/accuknox-wisecow-devops)
- [GitHub Actions runs](https://github.com/sindhupriya5e1/accuknox-wisecow-devops/actions)
- [GHCR package](https://github.com/sindhupriya5e1/accuknox-wisecow-devops/pkgs/container/accuknox-wisecow-devops)

## 3. Deploy to Minikube on Windows

Open Command Prompt or PowerShell in the cloned repository folder.

Start Minikube and check the node:

```powershell
minikube start --driver=docker
minikube status
minikube kubectl -- get nodes
```

Enable the NGINX Ingress addon:

```powershell
minikube addons enable ingress
```

Apply the manifests and wait for the rollout:

```powershell
minikube kubectl -- apply -f k8s/namespace.yaml
minikube kubectl -- apply -f k8s/deployment.yaml
minikube kubectl -- apply -f k8s/service.yaml
minikube kubectl -- apply -f k8s/ingress.yaml
minikube kubectl -- -n wisecow rollout status deployment/wisecow
minikube kubectl -- -n wisecow get pods,svc,ingress
```

Expected resources:

- Two Wisecow pods, each `1/1 Running`.
- Service `wisecow` with port `4499/TCP`.
- Ingress `wisecow` with host `wisecow.local`.

### If you want to use a locally built image

Build the image inside Minikube:

```powershell
minikube image build -t wisecow:local .
minikube kubectl -- -n wisecow set image deployment/wisecow wisecow=wisecow:local
minikube kubectl -- -n wisecow edit deployment wisecow
```

In the editor, change the Wisecow container's `imagePullPolicy: Always` to `imagePullPolicy: IfNotPresent`, then save and exit. This is required so Kubernetes uses the image already loaded in Minikube rather than trying to pull it from a registry. Keep `Always` when using the GHCR image.

### Test the Service without Ingress

In a terminal, run:

```powershell
minikube kubectl -- -n wisecow port-forward svc/wisecow 4499:4499
```

Keep this terminal open and visit [http://localhost:4499](http://localhost:4499) in your browser. Press `Ctrl+C` in the terminal to stop port-forwarding.

## 4. Configure the Windows hosts file and test HTTP Ingress

First check the current Ingress address:

```powershell
minikube kubectl -- -n wisecow get ingress
```

The current local Minikube output previously showed `192.168.49.2`. **Use the address shown by your own current command** if it differs.

1. Search for Notepad in the Windows Start menu.
2. Right-click Notepad and select **Run as administrator**.
3. In Notepad, choose **File → Open**.
4. Browse to `C:\Windows\System32\drivers\etc\hosts`. In the file picker, change the file type from **Text Documents** to **All Files**.
5. Add one line at the bottom, replacing the IP if your Ingress address is different:

```text
192.168.49.2 wisecow.local
```

6. Save with `Ctrl+S`.

Open **Command Prompt as Administrator** and run:

```cmd
ipconfig /flushdns
ping wisecow.local
```

The ping output should resolve the name to the Ingress IP. ICMP ping replies are not required; the important part is that the hostname resolves to the correct IP.

Now open [http://wisecow.local](http://wisecow.local).

If the page does not load, inspect the controller, Ingress, and Service endpoints:

```powershell
minikube kubectl -- -n ingress-nginx get pods,svc
minikube kubectl -- -n wisecow describe ingress wisecow
minikube kubectl -- -n wisecow get endpoints wisecow
```

Minikube may print additional access instructions after enabling Ingress. If it specifically asks you to run `minikube tunnel`, open a separate Administrator terminal, run that command, and keep it open while testing.

## 5. Configure HTTPS for local testing

The Ingress manifest references a TLS Secret named `wisecow-tls` in namespace `wisecow`. Generate a self-signed certificate for local demonstration only. Browsers will show a certificate warning because it is not issued by a publicly trusted certificate authority.

### Generate the certificate

Open **Git Bash** in the repository root and run:

```bash
mkdir -p .tls
openssl req -x509 -nodes -days 30 -newkey rsa:2048 \
  -keyout .tls/tls.key -out .tls/tls.crt \
  -subj "/CN=wisecow.local" \
  -addext "subjectAltName=DNS:wisecow.local"
```

### Create the Kubernetes TLS Secret

Return to **PowerShell** in the repository root and run:

```powershell
minikube kubectl -- -n wisecow create secret tls wisecow-tls --cert=.tls/tls.crt --key=.tls/tls.key --dry-run=client -o yaml | minikube kubectl -- apply -f -
minikube kubectl -- apply -f k8s/ingress.yaml
minikube kubectl -- -n wisecow get secret wisecow-tls
```

The Secret should appear in namespace `wisecow`. Now open [https://wisecow.local](https://wisecow.local). For this self-signed local certificate, use the browser's advanced option to proceed only if you understand and accept the local testing warning.

For production, use a trusted certificate (for example, cert-manager with Let's Encrypt) and a domain you control. Do not use this self-signed certificate as a production trust solution.

**Security:** Never commit `.tls/tls.key`, `.tls/tls.crt`, private keys, credentials, or a Secret manifest containing decoded key material. The repository's `.gitignore` excludes generated `.tls` files.

## 6. Optional Kubernetes deployment workflow

The **Deploy to Kubernetes** workflow supports:

- Manual deployment from **Actions → Deploy to Kubernetes → Run workflow**, with an image tag input.
- Automatic deployment after a successful push build on `main`, only when repository variable `ENABLE_K8S_DEPLOY` is set to `true`.

It runs on a self-hosted runner with labels `self-hosted`, `windows`, `x64`, and `k8s`. That runner must have `kubectl` installed and its current kubeconfig must point to the intended Kubernetes cluster. The workflow applies the manifests, updates the Deployment image, and waits for rollout completion.

A self-hosted runner can access only clusters reachable from the machine/network where it runs. A GitHub-hosted runner cannot reach a Minikube cluster that exists only on your laptop. Do not expose your laptop's Kubernetes API publicly just to make this workflow work.

## 7. Useful troubleshooting commands

```powershell
minikube status
minikube kubectl -- get nodes
minikube kubectl -- -n wisecow get deploy,pods,svc,ingress
minikube kubectl -- -n wisecow describe deployment wisecow
minikube kubectl -- -n wisecow logs deployment/wisecow
minikube kubectl -- -n wisecow get endpoints wisecow
minikube kubectl -- -n ingress-nginx get pods,svc
minikube image ls
```

- **ImagePullBackOff:** verify the image name/tag and GHCR package visibility. For a private package, configure an imagePullSecret.
- **Local image pull failure:** verify the image exists in Minikube and set `imagePullPolicy: IfNotPresent` for that local image.
- **Hostname does not resolve:** verify the hosts file line and IP address; run `ipconfig /flushdns` in an Administrator Command Prompt.
- **Ingress returns 404/502:** check Ingress controller pods, Ingress events, Service selector, and Service endpoints.
- **HTTPS has no certificate:** check that Secret `wisecow-tls` exists in namespace `wisecow` and that the certificate includes the `wisecow.local` DNS Subject Alternative Name.
- **Windows reports elevation required:** run Notepad or Command Prompt as Administrator.

## 8. Assessment evidence checklist

The following items reflect the latest evidence available for this repository and local cluster:

- [x] GitHub Actions shell validation and Docker image build passed.
- [x] CI HTTP smoke test passed.
- [x] GHCR image publishing passed.
- [x] Kubernetes deployment workflow passed on the configured self-hosted runner.
- [x] Local Minikube showed two Wisecow pods as `1/1 Running`.
- [x] Local Wisecow Service and Ingress resources were created.
- [ ] Windows hosts file updated and `wisecow.local` resolves to the current Ingress IP.
- [ ] Application opened successfully at `http://wisecow.local`.
- [ ] TLS Secret created and application tested at `https://wisecow.local`.
- [ ] Genuine screenshots captured for GitHub Actions, GHCR package, Kubernetes pods/services/Ingress, and HTTP/HTTPS browser tests.

Only mark the remaining items complete after performing the tests on the actual machine. Save genuine screenshots in a `screenshots/` directory if required by the assessment. Do not use fabricated screenshots or claim a local test passed without running it.

## Upstream attribution and license

The original Wisecow application is based on [nyrahul/wisecow](https://github.com/nyrahul/wisecow). This repository adds containerization, Kubernetes deployment resources, CI/CD automation, and local Ingress/TLS instructions. Retain the upstream attribution and license notices when redistributing or modifying the source.

See [LICENSE](LICENSE) for the Apache License 2.0.
