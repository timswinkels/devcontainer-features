# Without its recommended packages, curl comes without CA certificates. The build stops if that ever changes.
FROM debian:bookworm-slim
RUN apt-get update \
    && apt-get install -y --no-install-recommends curl \
    && rm -rf /var/lib/apt/lists/* \
    && test ! -e /etc/ssl/certs/ca-certificates.crt
