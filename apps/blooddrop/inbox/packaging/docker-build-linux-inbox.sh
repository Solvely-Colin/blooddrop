#!/usr/bin/env bash
# Run build-linux-inbox.sh inside an Ubuntu 24.04 ARM64 Docker container.
#
# The Docker engine must be aarch64 (for example the dedicated colima-bdca3d
# local VM). Select a context with DOCKER_CONTEXT or --context. Outputs land in
# --out (default: <repo>/build). --work (default: <out>/inbox-work) is the
# work parent: each run uses a fresh temporary scratch directory there and
# removes only that directory, keeping the verified download cache. The source
# tree is mounted read-only.
#
# Usage: DOCKER_CONTEXT=colima-bdca3d docker-build-linux-inbox.sh [--out DIR] [--work DIR]
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
REPO="$(cd "$HERE/../../../.." && pwd)"
IMAGE="blooddrop-inbox-noble-arm64:local"
OUT=""
WORK=""

usage() {
  sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --out) OUT=${2:?missing value for --out}; shift 2 ;;
    --work) WORK=${2:?missing value for --work}; shift 2 ;;
    --context) DOCKER_CONTEXT=${2:?missing value for --context}; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'docker-build-linux-inbox: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

die() { printf 'docker-build-linux-inbox: FAIL: %s\n' "$*" >&2; exit 1; }
say() { printf '[inbox-docker] %s\n' "$*"; }

command -v docker >/dev/null 2>&1 || die "docker is not installed"
ctx_args=()
if [ -n "${DOCKER_CONTEXT:-}" ]; then ctx_args=(--context "$DOCKER_CONTEXT"); fi

[ -z "$OUT" ] && OUT="$REPO/build"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
[ -z "$WORK" ] && WORK="$OUT/inbox-work"
mkdir -p "$WORK"
WORK="$(cd "$WORK" && pwd)"

machine="$(docker "${ctx_args[@]}" info --format '{{.Architecture}}')" || die "cannot reach Docker engine"
[ "$machine" = "aarch64" ] || die "Docker engine architecture is '$machine', need aarch64 for Ubuntu 24.04 ARM64"

say "building package on Docker ${DOCKER_CONTEXT:-default context} ($machine)"
docker "${ctx_args[@]}" build --pull=false -t "$IMAGE" -f "$HERE/Dockerfile" "$HERE"
docker "${ctx_args[@]}" run --rm \
  -v "$REPO:/src:ro" \
  -v "$OUT:/out" \
  -v "$WORK:/work" \
  -e INBOX_BLOOD_CACHE_DIR=/tmp/blood-cache \
  "$IMAGE" \
  "/src/apps/blooddrop/inbox/packaging/build-linux-inbox.sh" --src /src --out /out --work /work
