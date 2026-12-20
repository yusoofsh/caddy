FROM golang:1.27.4-alpine@sha256:70bd7ddea8b6cbe5d6943cde279d6b67feb10cc924fb9100d1d8757c1575b280 AS toolchain
FROM caddy:2-builder-alpine@sha256:9b3b78b3c3217d80a9c3b1ed0bef225f88a08b13b6ab49d2acb9c25236ce2d8b AS builder

COPY --from=toolchain /usr/local/go /opt/go
ENV PATH="/opt/go/bin:${PATH}" GOROOT=/opt/go GOTOOLCHAIN=local

# Build Caddy from the upstream development branch. The surrounding image
# stages provide the reproducible Go/Alpine toolchain and runtime hardening;
# the application source is a verified snapshot of upstream `master`.
ARG CADDY_COMMIT=679806f92d49e5b494200f2e90a93f228203a418
RUN go version && GOMAXPROCS=2 GOMEMLIMIT=1600MiB GOFLAGS=-p=2 xcaddy build "${CADDY_COMMIT}" \
  --with github.com/caddy-dns/cloudflare@v0.2.4 \
  --with github.com/WeidiDeng/caddy-cloudflare-ip@v0.0.0-20231130002422-f53b62aa13cb \
  --with github.com/lucaslorentz/caddy-docker-proxy/v2@v2.13.1 \
  --with github.com/hslatman/caddy-crowdsec-bouncer/http@v0.15.1 \
  --with github.com/hslatman/caddy-crowdsec-bouncer/appsec@v0.15.1 \
  --replace go.mongodb.org/mongo-driver=go.mongodb.org/mongo-driver@v1.17.7 \
  --replace go.opentelemetry.io/otel/exporters/otlp/otlptrace=go.opentelemetry.io/otel/exporters/otlp/otlptrace@v1.46.0 \
  --replace go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracegrpc=go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracegrpc@v1.46.0 \
  --replace go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp=go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracehttp@v1.46.0 \
  --replace go.opentelemetry.io/otel/sdk=go.opentelemetry.io/otel/sdk@v1.47.0 \
  --replace golang.org/x/net=golang.org/x/net@v0.62.0 \
  --replace golang.org/x/crypto=golang.org/x/crypto@v0.58.0 \
  --replace golang.org/x/text=golang.org/x/text@v0.43.0 \
  --replace google.golang.org/grpc=google.golang.org/grpc@v1.85.0

FROM caddy:2-alpine@sha256:003a97808e781aa9f7e75cc2f43d34d461099031faf5e20faefb9f61126836f0

RUN apk add --no-cache bash

COPY --from=builder /usr/bin/caddy /usr/bin/caddy
COPY entrypoint.sh /entrypoint.sh

# File capabilities inherited from the base otherwise make exec fail when the
# discovery controller drops all capabilities. The serving container receives
# NET_BIND_SERVICE explicitly through Compose instead.
RUN setcap -r /usr/bin/caddy && chmod +x /entrypoint.sh

ARG CADDY_COMMIT=679806f92d49e5b494200f2e90a93f228203a418
LABEL io.yusoofsh.upstream.revision="${CADDY_COMMIT}"

CMD ["/entrypoint.sh"]
