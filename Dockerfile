FROM debian:bookworm-slim

RUN apt-get update \
    && apt-get install -y --no-install-recommends bash cowsay fortune-mod fortunes-min netcat-openbsd socat ca-certificates \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 wisecow \
    && useradd --system --uid 10001 --gid 10001 --create-home --home-dir /app wisecow

WORKDIR /app
COPY --chown=10001:10001 wisecow.sh /app/wisecow.sh
RUN sed -i 's/\r$//' /app/wisecow.sh && chmod 0555 /app/wisecow.sh

ENV PATH="/usr/games:${PATH}" \
    SRVPORT=4499

USER 10001:10001
EXPOSE 4499

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD nc -z 127.0.0.1 4499 || exit 1

ENTRYPOINT ["/bin/bash", "/app/wisecow.sh"]
