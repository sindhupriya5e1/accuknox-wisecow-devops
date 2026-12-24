#!/usr/bin/env bash
set -Eeuo pipefail

SRVPORT="${SRVPORT:-4499}"
RSPFILE="/tmp/wisecow-response"

cleanup() {
  rm -f "$RSPFILE"
}
trap cleanup EXIT

command -v cowsay >/dev/null 2>&1 || { echo "cowsay is required" >&2; exit 1; }
command -v fortune >/dev/null 2>&1 || { echo "fortune is required" >&2; exit 1; }
command -v nc >/dev/null 2>&1 || { echo "netcat is required" >&2; exit 1; }

echo "Wisecow listening on port ${SRVPORT}"

while true; do
  # Serve one HTTP request per netcat connection.
  {
    IFS= read -r request || true
    while IFS= read -r header && [[ -n "$header" ]]; do :; done
    message="$(fortune | cowsay)"
    printf 'HTTP/1.1 200 OK\r\n'
    printf 'Content-Type: text/plain; charset=utf-8\r\n'
    printf 'Connection: close\r\n'
    printf 'Content-Length: %s\r\n\r\n' "${#message}"
    printf '%s' "$message"
  } | nc -l -p "$SRVPORT" -q 1
  sleep 0.1
done
