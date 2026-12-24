# Wisecow on Kubernetes — AccuKnox DevOps Practical Assessment

Containerize the [Wisecow application](https://github.com/nyrahul/wisecow), deploy it to Kubernetes, publish images through GitHub Actions, and expose it over HTTPS using an Ingress TLS secret.

> This repository contains the deployment implementation and instructions. A successful GitHub Actions build does not prove that a Kubernetes cluster has been deployed; complete the local-cluster validation steps below and attach your own screenshots before submission.

## Architecture

```text
Developer push
     |
     v
GitHub Actions (build-and-push.yml)
     |
     +--> Build Docker image
     +--> Run shell syntax validation
     +--> Push image to GitHub Container Registry (GHCR)
                                      |
                                      v
                             Kubernetes Deployment
                                      |
                                ClusterIP Service
                                      |
                              Ingress Controller
                                      |
                               HTTPS / TLS
```

## Repository layout

- `Dockerfile`, `wisecow.sh`: application container.
- `k8s/namespace.yaml`, `deployment.yaml`, `service.yaml`: Kubernetes workload.
- `k8s/ingress.yaml`: HTTPS ingress example.
- `scripts/deploy-local.sh`: deploy the GHCR image to your current kubectl context.
- `scripts/create-self-signed-tls.sh`: create a local test certificate and Kubernetes TLS secret.
- `.github/workflows/build-and-push.yml`: CI image build and GHCR publishing.
- `.github/workflows/deploy.yml`: optional deployment from a self-hosted runner with cluster access.

## 1. Run locally with Docker

Requirements: Docker Desktop or Docker Engine.

```bash
docker build -t wisecow:local .
docker run --rm -d --name wisecow -p 4499:4499 wisecow:local
docker logs -f wisecow
```

Open http://localhost:4499. Stop it with `docker stop wisecow`.

The Dockerfile uses a Linux shell script with LF line endings. `.gitattributes` enforces LF for shell and YAML files to prevent the Windows `bash\r` startup error.

## 2. Deploy to Kubernetes

Requirements: a working Kubernetes cluster and `kubectl`. For local testing, use Docker Desktop Kubernetes, Minikube, or kind.

The recommended path is to publish the image with GitHub Actions, then deploy the public GHCR package. The workflow publishes `latest` on the default branch and an immutable `sha-<full-commit-sha>` tag for each push. Ensure the GHCR package is public for clusters that do not have an image pull secret.

You can deploy the latest image using `bash scripts/deploy-local.sh`. Override the image with `IMAGE=ghcr.io/<owner>/accuknox-wisecow-devops:<tag> bash scripts/deploy-local.sh`.

```bash
bash scripts/deploy-local.sh
kubectl -n wisecow rollout status deployment/wisecow
kubectl -n wisecow get pods,svc
```

Test without an Ingress:

```bash
kubectl -n wisecow port-forward svc/wisecow 4499:4499
```

Open http://localhost:4499 in a browser.

## 3. Configure TLS / HTTPS

An Ingress controller (such as ingress-nginx) must be installed in the cluster. The TLS setup script creates a self-signed certificate for local testing only: Create a TLS certificate/key pair for a hostname you control. For a local demonstration, a self-signed certificate is acceptable for testing only.

```bash
kubectl -n wisecow create secret tls wisecow-tls \
  --cert=./tls.crt --key=./tls.key
kubectl apply -f k8s/ingress.yaml
kubectl -n wisecow get ingress
```

The example Ingress host is `wisecow.local`. Map it to your ingress controller address in your machine's hosts file, then visit https://wisecow.local. For a local Minikube setup, run `minikube addons enable ingress` first. For Docker Desktop Kubernetes, install an ingress controller separately. A self-signed certificate will show a browser warning; use a trusted certificate (for example, cert-manager with Let's Encrypt) for a public production endpoint.

Do not commit `tls.crt`, `tls.key`, Kubernetes secret manifests containing private keys, or credentials.

## 4. GitHub Actions — build and publish

The workflow builds and pushes an image to GHCR on pushes to `main`. It uses the repository's automatically provided `GITHUB_TOKEN`; no Docker Hub password is needed.

After the first successful workflow run, check the **Packages** section of your GitHub account. If the package is private, make it public in the package settings or configure Kubernetes imagePullSecrets for private pulls.

The workflow validates shell syntax, builds and starts a container, checks that HTTP returns a non-empty Wisecow response, and then builds and publishes the image. GitHub-hosted runners cannot reach a Kubernetes cluster running only on your laptop.

## 5. Continuous deployment (optional self-hosted runner)

The `deploy.yml` workflow supports both manual deployment and opt-in automatic deployment after a successful image build. It requires a secured self-hosted GitHub Actions runner labelled `self-hosted`, `linux`, `x64`, `k8s`. Install and configure kubectl on that runner and grant it access to the target cluster.

For automatic deployment, add repository variable `ENABLE_K8S_DEPLOY=true`. The workflow then deploys the exact commit-SHA image after the image build succeeds. Optionally set repository variable `K8S_NAMESPACE` if using a namespace other than `wisecow`. For manual deployment, use **Actions → Deploy to Kubernetes → Run workflow** and provide an image tag.

A GitHub-hosted runner cannot access a Kubernetes cluster that exists only on your laptop. Do not expose a laptop Kubernetes API to the public internet merely to make hosted CI deploy to it.

## 6. Useful verification commands

```bash
kubectl -n wisecow get deploy,pods,svc,ingress
kubectl -n wisecow describe deployment wisecow
kubectl -n wisecow logs deployment/wisecow
kubectl -n wisecow rollout status deployment/wisecow
```

## Assessment evidence checklist

- [ ] Docker image builds successfully.
- [ ] Container stays running and http://localhost:4499 serves the Wisecow response.
- [ ] Kubernetes Deployment reaches the desired Ready replica count.
- [ ] Kubernetes Service is reachable using port-forward or Ingress.
- [ ] GitHub Actions build-and-push workflow succeeds and image appears in GHCR.
- [ ] TLS secret exists and HTTPS works through the Ingress controller.
- [ ] Deployment workflow succeeds on a configured self-hosted runner (if demonstrating CD).
- [ ] Add genuine screenshots of your own terminal, Actions run, Kubernetes resources, and HTTPS browser test under `screenshots/`.

## Upstream application and attribution

The Wisecow shell application is based on [nyrahul/wisecow](https://github.com/nyrahul/wisecow). Review and retain the upstream project's license and notices when redistributing its source. This repository adds container and Kubernetes deployment configuration for the practical assessment.

## Troubleshooting

- **`/usr/bin/env: 'bash\r': No such file or directory`**: ensure `wisecow.sh` uses LF line endings; run `git add --renormalize .` and rebuild with `docker build --no-cache`.
- **Container exits immediately**: inspect `docker logs <container>`; verify `fortune`, `cowsay`, and `nc` are installed.
- **ImagePullBackOff**: check the GHCR image name/tag and package visibility or imagePullSecret.
- **Ingress has no address**: install an Ingress controller and check its Service.
- **TLS secret not found**: create `wisecow-tls` in the same namespace as the Ingress.

## License

This repository includes the Apache License 2.0 from the upstream Wisecow project. The application source is based on [nyrahul/wisecow](https://github.com/nyrahul/wisecow); retain the license and attribution when redistributing or modifying it.
