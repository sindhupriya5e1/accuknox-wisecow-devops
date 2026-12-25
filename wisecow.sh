#!/usr/bin/env bash
set -Eeuo pipefail

SRVPORT="${SRVPORT:-4499}"

command -v cowsay >/dev/null 2>&1 || { echo "cowsay is required" >&2; exit 1; }
command -v fortune >/dev/null 2>&1 || { echo "fortune is required" >&2; exit 1; }
command -v nc >/dev/null 2>&1 || { echo "netcat is required" >&2; exit 1; }

echo "Wisecow listening on port ${SRVPORT}"

# One HTTP response per connection. Keep request parsing out of the
# response pipeline so netcat can reliably send the body and close.
while true; do
  message="$(fortune | cowsay)"
  {
    printf 'HTTP/1.1 200 OK\r\n'
    printf 'Content-Type: text/plain; charset=utf-8\r\n'
    printf 'Connection: close\r\n'
    printf 'Content-Length: %s\r\n\r\n' "$(printf '%s' "$message" | wc -c)"
    printf '%s' "$message"
  } | nc -l -p "$SRVPORT" -q 1
  sleep 0.1
done
