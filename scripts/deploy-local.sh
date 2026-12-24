#!/usr/bin/env bash
set -Eeuo pipefail

IMAGE="${IMAGE:-ghcr.io/sindhupriya5e1/accuknox-wisecow-devops:latest}"
NAMESPACE="${NAMESPACE:-wisecow}"

command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required" >&2; exit 1; }
kubectl cluster-info >/dev/null

kubectl apply -f k8s/namespace.yaml
kubectl -n "$NAMESPACE" apply -f k8s/service.yaml
kubectl -n "$NAMESPACE" apply -f k8s/deployment.yaml
kubectl -n "$NAMESPACE" set image deployment/wisecow "wisecow=$IMAGE"
kubectl -n "$NAMESPACE" rollout status deployment/wisecow --timeout=180s
kubectl -n "$NAMESPACE" get deployment,pods,service
echo "Wisecow deployed. Run: kubectl -n $NAMESPACE port-forward svc/wisecow 4499:4499"
