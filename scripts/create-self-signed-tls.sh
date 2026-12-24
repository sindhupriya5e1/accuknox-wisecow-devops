#!/usr/bin/env bash
set -Eeuo pipefail

NAMESPACE="${NAMESPACE:-wisecow}"
HOST="${HOST:-wisecow.local}"
OUT_DIR="${OUT_DIR:-./.tls}"

command -v openssl >/dev/null 2>&1 || { echo "openssl is required" >&2; exit 1; }
command -v kubectl >/dev/null 2>&1 || { echo "kubectl is required" >&2; exit 1; }

mkdir -p "$OUT_DIR"
chmod 700 "$OUT_DIR"
openssl req -x509 -nodes -days 30 -newkey rsa:2048 \
  -keyout "$OUT_DIR/tls.key" -out "$OUT_DIR/tls.crt" \
  -subj "/CN=$HOST" -addext "subjectAltName=DNS:$HOST"
kubectl -n "$NAMESPACE" create secret tls wisecow-tls \
  --cert="$OUT_DIR/tls.crt" --key="$OUT_DIR/tls.key" \
  --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -f k8s/ingress.yaml
echo "TLS secret installed in namespace $NAMESPACE for $HOST."
echo "Self-signed certificate is for testing only; browsers will warn unless you trust it."
