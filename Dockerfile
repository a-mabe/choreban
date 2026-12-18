# Choreban: the Go server with the Flutter web build it serves, in one image.
# See docs/deployment.md ("Running with Docker Compose").
#
# The web build and the server are built on the build machine's own
# architecture and the server is cross-compiled, so the image can be built
# for a Raspberry Pi (linux/arm64) from any machine.

# 1. The Flutter web build. Its output is the same on every architecture.
# Flutter is installed from its official repository at a pinned version
# (keep FLUTTER_VERSION in step with the Flutter used to develop the app).
FROM --platform=$BUILDPLATFORM debian:bookworm-slim AS web
ARG FLUTTER_VERSION=3.47.9
RUN apt-get update \
    && apt-get install -y --no-install-recommends ca-certificates curl git unzip xz-utils \
    && rm -rf /var/lib/apt/lists/* \
    && git clone --depth 1 --branch "$FLUTTER_VERSION" https://github.com/flutter/flutter.git /opt/flutter
ENV PATH=/opt/flutter/bin:$PATH
RUN git config --global --add safe.directory /opt/flutter \
    && flutter config --no-analytics --enable-web \
    && flutter precache --web
WORKDIR /src/app
COPY app/pubspec.yaml app/pubspec.lock ./
RUN flutter pub get
COPY app/ ./
RUN flutter build web --release

# 2. The server: pure Go (no cgo), so it runs on a minimal image.
FROM --platform=$BUILDPLATFORM golang:1.27-alpine AS server
ARG TARGETOS TARGETARCH
WORKDIR /src/server
COPY server/go.mod server/go.sum ./
RUN go mod download
COPY server/ ./
RUN CGO_ENABLED=0 GOOS=$TARGETOS GOARCH=$TARGETARCH \
    go build -trimpath -o /out/choreban ./cmd/choreban

# 3. The running image.
FROM alpine:3
RUN addgroup -S choreban && adduser -S -G choreban -u 10001 choreban \
    && mkdir /data && chown choreban:choreban /data
COPY --from=server /out/choreban /app/choreban
COPY --from=web /src/app/build/web /app/web

ENV CHOREBAN_ADDR=:8080 \
    CHOREBAN_DB=/data/choreban.db \
    CHOREBAN_WEB=/app/web

USER choreban
VOLUME /data
EXPOSE 8080
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
    CMD wget -qO- http://127.0.0.1:8080/api/health >/dev/null || exit 1
ENTRYPOINT ["/app/choreban"]
