# Build environment for the Ubuntu 24.04 ARM64 Linux Inbox package.
# Build on an aarch64 Docker engine, for example the dedicated colima-bdca3d VM:
#   docker --context colima-bdca3d build -t blooddrop-inbox-noble-arm64 \
#     -f apps/blooddrop/inbox/packaging/Dockerfile apps/blooddrop/inbox/packaging
FROM ubuntu:24.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
      clang binutils dpkg-dev git ca-certificates curl xz-utils zstd file \
    && rm -rf /var/lib/apt/lists/*
WORKDIR /work
