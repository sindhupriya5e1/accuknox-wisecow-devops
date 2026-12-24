FROM alpine:3.21

RUN apk add --no-cache bash cowsay fortune ncurses netcat-openbsd \
    && addgroup -S wisecow \
    && adduser -S -G wisecow -h /app wisecow

WORKDIR /app
COPY --chown=wisecow:wisecow wisecow.sh /app/wisecow.sh
RUN chmod 0555 /app/wisecow.sh

USER wisecow
EXPOSE 4499
ENV SRVPORT=4499

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD nc -z 127.0.0.1 4499 || exit 1

ENTRYPOINT ["/bin/bash", "/app/wisecow.sh"]
