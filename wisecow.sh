#!/usr/bin/env bash
set -euo pipefail

SRVPORT="${SRVPORT:-4499}"

if [[ "${1:-}" == "handle" ]]; then
  while IFS= read -r line; do
    [[ -z "$line" || "$line" == $'\r' ]] && break
  done
  message="$(fortune | cowsay)"
  printf 'HTTP/1.1 200 OK\r\n'
  printf 'Content-Type: text/plain; charset=utf-8\r\n'
  printf 'Connection: close\r\n'
  printf 'Content-Length: %s\r\n\r\n' "$(printf '%s' "$message" | wc -c)"
  printf '%s' "$message"
  exit 0
fi

command -v cowsay >/dev/null 2>&1 || { echo "cowsay is required" >&2; exit 1; }
command -v fortune >/dev/null 2>&1 || { echo "fortune is required" >&2; exit 1; }
command -v socat >/dev/null 2>&1 || { echo "socat is required" >&2; exit 1; }

echo "Wisecow listening on port ${SRVPORT}"
exec socat TCP-LISTEN:"${SRVPORT}",reuseaddr,fork EXEC:"/bin/bash $0 handle"
