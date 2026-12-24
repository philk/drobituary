# Builds the Linux daemon and puts it in a small image:
#   docker build -t drobo-exporter .
# Or takes just the program out, which runs on any Linux of the same kind of processor and needs only curl:
#   docker build --target program --output out .
# The build runs on this computer's own kind of processor and makes a program for the one that was asked for with
# --platform.
FROM --platform=$BUILDPLATFORM debian:trixie-slim AS build
ARG TARGETARCH
RUN set -eu; \
    case "$TARGETARCH" in amd64) cpu=x86_64; gcc=gcc-x86-64-linux-gnu ;; arm64) cpu=aarch64; gcc=gcc-aarch64-linux-gnu ;; *) echo "No build for $TARGETARCH" >&2; exit 1 ;; esac; \
    echo "$cpu-unknown-linux-musl" > /target; \
    dpkg --add-architecture "$TARGETARCH"; apt-get update; \
    apt-get install -y --no-install-recommends ca-certificates clang curl gcc "$gcc" git libc6-dev lld musl-dev "musl-dev:$TARGETARCH"
ARG BLOOD=0.0.21
RUN set -eu; \
    case "$(uname -m)" in x86_64) host=linux-x86_64 ;; aarch64) host=linux-arm64 ;; *) echo "Blood has no build for $(uname -m)" >&2; exit 1 ;; esac; \
    mkdir /blood /download; cd /download; \
    base="https://github.com/anomalyco/blood/releases/download/v$BLOOD"; archive="blood-$BLOOD-$host.tar.gz"; \
    curl -fsSLO "$base/$archive"; curl -fsSLO "$base/SHA256SUMS.txt"; \
    grep "  $archive\$" SHA256SUMS.txt > one; sha256sum -c one; \
    tar -xzf "$archive" -C /blood
ENV PATH="/blood:$PATH"
WORKDIR /src
COPY . .
RUN blood pkg fetch && blood test --all-reaching drobo_exporter drobo && blood build drobo_exporter.main --target "$(cat /target)" -o /drobo_exporter

FROM scratch AS program
COPY --from=build /drobo_exporter /drobo_exporter

FROM alpine:3.22
# curl posts the alerts.
RUN apk add --no-cache curl
COPY --from=build /drobo_exporter /usr/local/bin/drobo_exporter
USER nobody
EXPOSE 9750
HEALTHCHECK CMD curl -fs "http://127.0.0.1:${DROBO_PORT:-9750}/healthz" || exit 1
ENTRYPOINT ["drobo_exporter"]
