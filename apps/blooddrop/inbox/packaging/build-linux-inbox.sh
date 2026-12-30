#!/usr/bin/env bash
# Repeatable Ubuntu 24.04 ARM64 Linux Inbox package.
#
# Builds only blooddrop.inbox.main from the pinned Blood workspace, linking
# static OpenSSL 3.5 (plus its zlib and zstd static dependencies) extracted
# from maintained Debian 13 (trixie) development archives. The pinned Blood
# patches and DTLS adapter are applied unchanged; the result dynamically links
# only glibc (<= 2.39) and the loader and is checked by check-elf.sh.
#
# Usage: build-linux-inbox.sh [--src DIR] [--out DIR] [--work DIR]
#   --src   Community source tree (default: repository root)
#   --out   Output directory for blooddrop-inbox, inbox.html, licenses
#           (default: <src>/build-linux-inbox)
#   --work  Private scratch/cache directory (default: <out>/work)
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
DEFAULT_SRC="$(cd "$SCRIPT_DIR/../../../.." && pwd)"

# Pinned inputs. Digests are SHA-256 of the exact downloaded archive.
BLOOD_VERSION="0.0.25"
BLOOD_BASE="e37f4ce076ad2858602d47cb2320f232ef2f3a62"
BLOOD_UPSTREAM="https://github.com/anomalyco/blood.git"
BLOOD_COMPILER_URL="https://github.com/anomalyco/blood/releases/download/v0.0.25/blood-0.0.25-linux-arm64.tar.gz"
BLOOD_COMPILER_SHA="68a0dd09f4386ee8a39c4120857e015fc94afa1830ca98341bb7a0fb294b2249"

# Debian 13 (trixie) arm64 development archives. OpenSSL 3.5.9 provides
# BIO_s_dgram_mem; its static libcrypto.a references zlib and zstd, so those
# static archives are pinned from the same maintained release.
OPENSSL_UPSTREAM_VERSION="3.5.9"
OPENSSL_PKG_VERSION="3.5.9-1~deb13u1"
OPENSSL_DEV_URL="https://deb.debian.org/debian/pool/main/o/openssl/libssl-dev_3.5.9-1~deb13u1_arm64.deb"
OPENSSL_DEV_SHA="465ce1c3fb062bdfda604213697a4edd2f2308c117c502351b6ab479623b8e21"
OPENSSL_RUNTIME_URL="https://deb.debian.org/debian/pool/main/o/openssl/libssl3t64_3.5.9-1~deb13u1_arm64.deb"
OPENSSL_RUNTIME_SHA="18edc2b123e8e81efcc14ea5502454b4505285aa9d3325c22315e9304acb25ca"

ZLIB_PKG_VERSION="1.3.dfsg+really1.3.1-1+deb13u1"
ZLIB_DEV_URL="https://deb.debian.org/debian/pool/main/z/zlib/zlib1g-dev_1.3.dfsg+really1.3.1-1+deb13u1_arm64.deb"
ZLIB_DEV_SHA="b8f6740af90accda9a571ae7f3e5b0a40a83c2e9d095f4cab56b92b8ae744757"

ZSTD_PKG_VERSION="1.5.7+dfsg-1"
ZSTD_DEV_URL="https://deb.debian.org/debian/pool/main/libz/libzstd/libzstd-dev_1.5.7+dfsg-1_arm64.deb"
ZSTD_DEV_SHA="05cf42de5c9fdf17f49f663b47bfe736f10fbc7080fcc3a86ac43d5d670de149"

MAX_GLIBC="2.39"
MACHINE="AArch64"

SRC="$DEFAULT_SRC"
OUT=""
WORK=""

usage() {
  sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'
}

while [ $# -gt 0 ]; do
  case "$1" in
    --src) SRC=${2:?missing value for --src}; shift 2 ;;
    --out) OUT=${2:?missing value for --out}; shift 2 ;;
    --work) WORK=${2:?missing value for --work}; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) printf 'build-linux-inbox: unknown argument: %s\n' "$1" >&2; exit 2 ;;
  esac
done

say() { printf '[inbox-package] %s\n' "$*"; }
die() { printf '[inbox-package] FAIL: %s\n' "$*" >&2; exit 1; }

SRC="$(cd "$SRC" && pwd)"
[ -z "$OUT" ] && OUT="$SRC/build-linux-inbox"
mkdir -p "$OUT"
OUT="$(cd "$OUT" && pwd)"
[ -z "$WORK" ] && WORK="$OUT/work"
mkdir -p "$WORK"
WORK="$(cd "$WORK" && pwd)"
mkdir -p "$WORK/cache" "$WORK/logs" "$OUT/licenses"

# --- 1. Environment checks -------------------------------------------------
[ "$(uname -s)" = "Linux" ] || die "must run on Linux (use docker-build-linux-inbox.sh on another host)"
[ "$(uname -m)" = "aarch64" ] || die "must run on aarch64 for the Ubuntu 24.04 ARM64 Inbox package"
for tool in clang ar readelf nm strings file dpkg-deb tar git sha256sum sort ldd; do
  command -v "$tool" >/dev/null 2>&1 || die "missing tool: $tool"
done
host_glibc=$(ldd --version | awk 'NR==1' | grep -oE '[0-9]+\.[0-9]+$' | awk 'NR==1')
[ -n "$host_glibc" ] || die "cannot determine host glibc version"
if [ "$(printf '%s\n%s\n' "$MAX_GLIBC" "$host_glibc" | sort -V | tail -n 1)" != "$MAX_GLIBC" ]; then
  die "host glibc $host_glibc exceeds $MAX_GLIBC; build on Ubuntu 24.04 ARM64 so the receiver keeps glibc <= $MAX_GLIBC"
fi
REAL_CLANG="$(command -v clang)"
[ -f "$SRC/apps/blooddrop/inbox/main.blood" ] || die "not a BloodDrop source tree: $SRC"
for patch in zip workspace packages; do
  [ -f "$SRC/patches/$patch.patch" ] || die "missing pinned patch: $SRC/patches/$patch.patch"
done
say "host Linux $(uname -r) aarch64 glibc $host_glibc, clang $("$REAL_CLANG" --version | awk 'NR==1')"

fetch() {
  local url=$1 sha=$2 dest=$3
  if [ -f "$dest" ] && printf '%s *%s\n' "$sha" "$dest" | sha256sum -c - >/dev/null 2>&1; then
    return 0
  fi
  rm -f "$dest.tmp"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL --retry 3 --proto '=https' -o "$dest.tmp" "$url"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$dest.tmp" "$url"
  else
    die "need curl or wget to download $url"
  fi
  printf '%s *%s\n' "$sha" "$dest.tmp" | sha256sum -c - >/dev/null || {
    rm -f "$dest.tmp"
    die "sha256 mismatch for $url"
  }
  mv "$dest.tmp" "$dest"
}

cached_deb() {
  local url=$1 sha=$2
  local dest="$WORK/cache/$(basename "$url")"
  fetch "$url" "$sha" "$dest"
  printf '%s\n' "$dest"
}

# --- 2. Pinned compiler and Debian development archives -------------------
say "fetching pinned Blood $BLOOD_VERSION compiler"
fetch "$BLOOD_COMPILER_URL" "$BLOOD_COMPILER_SHA" "$WORK/cache/blood-$BLOOD_VERSION-linux-arm64.tar.gz"
rm -rf "$WORK/toolchain"
mkdir -p "$WORK/toolchain"
tar -xzf "$WORK/cache/blood-$BLOOD_VERSION-linux-arm64.tar.gz" -C "$WORK/toolchain"
BLOOD="$WORK/toolchain/blood"
[ -x "$BLOOD" ] || die "Blood compiler missing after extraction"
case "$("$BLOOD" --version | awk 'NR==1')" in
  "blood $BLOOD_VERSION"*) ;;
  *) die "expected Blood $BLOOD_VERSION, got: $("$BLOOD" --version | awk 'NR==1')" ;;
esac

OPENSSL_DEV_DEB="$(cached_deb "$OPENSSL_DEV_URL" "$OPENSSL_DEV_SHA")"
OPENSSL_RUNTIME_DEB="$(cached_deb "$OPENSSL_RUNTIME_URL" "$OPENSSL_RUNTIME_SHA")"
ZLIB_DEV_DEB="$(cached_deb "$ZLIB_DEV_URL" "$ZLIB_DEV_SHA")"
ZSTD_DEV_DEB="$(cached_deb "$ZSTD_DEV_URL" "$ZSTD_DEV_SHA")"

# --- 3. Assemble the pinned Blood workspace -------------------------------
say "assembling pinned Blood workspace at $BLOOD_BASE"
# The work directory can be shared between container (root) and host users.
git_ws() { git -c safe.directory='*' -C "$WORK/blood" "$@"; }
if [ ! -d "$WORK/blood/.git" ]; then
  rm -rf "$WORK/blood"
  git init -q "$WORK/blood"
fi
git_ws config core.autocrlf false
if [ "$(git_ws rev-parse HEAD 2>/dev/null || true)" != "$BLOOD_BASE" ]; then
  git_ws fetch --depth=1 "$BLOOD_UPSTREAM" "$BLOOD_BASE"
  git_ws checkout -q --detach FETCH_HEAD
fi
[ "$(git_ws rev-parse HEAD)" = "$BLOOD_BASE" ] || die "workspace is not at pinned $BLOOD_BASE"
git_ws reset -q --hard "$BLOOD_BASE"
git_ws clean -qfdx
git_ws apply --check --whitespace=error-all \
  "$SRC/patches/zip.patch" "$SRC/patches/workspace.patch" "$SRC/patches/packages.patch"
git_ws apply \
  "$SRC/patches/zip.patch" "$SRC/patches/workspace.patch" "$SRC/patches/packages.patch"
cp -R "$SRC/apps/." "$WORK/blood/apps/"
cp -R "$SRC/pkg/." "$WORK/blood/pkg/"

# --- 4. Extract static OpenSSL 3.5 and dependency archives -----------------
say "extracting OpenSSL $OPENSSL_UPSTREAM_VERSION static development files"
rm -rf "$WORK/openssl-root" "$WORK/static"
mkdir -p "$WORK/openssl-root" "$WORK/static"
extract_deb() {
  local deb=$1 dest=$2
  mkdir -p "$dest"
  dpkg-deb --fsys-tarfile "$deb" | tar -x -C "$dest" --exclude='./usr/share/doc/*'
}
extract_deb "$OPENSSL_DEV_DEB" "$WORK/openssl-root"
extract_deb "$OPENSSL_RUNTIME_DEB" "$WORK/openssl-root"
extract_deb "$ZLIB_DEV_DEB" "$WORK/openssl-root"
extract_deb "$ZSTD_DEV_DEB" "$WORK/openssl-root"

libdir="$WORK/openssl-root/usr/lib/aarch64-linux-gnu"
for lib in libssl.a libcrypto.a libz.a libzstd.a; do
  [ -s "$libdir/$lib" ] || die "missing static library $lib in extracted archives"
done
[ -f "$WORK/openssl-root/usr/include/openssl/ssl.h" ] || die "missing OpenSSL headers"
[ -f "$WORK/openssl-root/usr/include/aarch64-linux-gnu/openssl/opensslconf.h" ] || die "missing OpenSSL configuration header"

cp "$libdir/libssl.a" "$WORK/static/libssl.a"
cp "$libdir/libcrypto.a" "$WORK/static/libcrypto.openssl.a"
cp "$libdir/libz.a" "$libdir/libzstd.a" "$WORK/static/"
# Blood's package link inputs are ssl and crypto only. Debian's libcrypto.a
# expects zlib and zstd at link time, so merge all three regular archives into
# one libcrypto.a. This preserves the pinned DTLS package without patching it.
(
  cd "$WORK/static"
  ar -M <<'AR'
CREATE libcrypto.a
ADDLIB libcrypto.openssl.a
ADDLIB libz.a
ADDLIB libzstd.a
SAVE
END
AR
  rm -f libcrypto.openssl.a libz.a libzstd.a
)
[ -s "$WORK/static/libcrypto.a" ] || die "failed to merge static libcrypto.a"

# --- 5. Build the Inbox only against the static archives ------------------
cat > "$WORK/toolchain/clang" <<EOF
#!/usr/bin/env bash
# Generated by build-linux-inbox.sh: expose static OpenSSL 3.5 headers and archives.
set -euo pipefail
exec "$REAL_CLANG" \\
  -I"$WORK/openssl-root/usr/include" \\
  -I"$WORK/openssl-root/usr/include/aarch64-linux-gnu" \\
  -L"$WORK/static" "\$@"
EOF
chmod 0755 "$WORK/toolchain/clang"

BUILT_DIR="$WORK/out"
mkdir -p "$BUILT_DIR"
rm -f "$BUILT_DIR/blooddrop-inbox"
BUILD_LOG="$WORK/logs/build.log"
say "loading pinned Blood workspace"
(
  cd "$WORK/blood"
  export BLOOD_CPU=generic
  export BLOOD_CC="$WORK/toolchain/clang"
  export BLOOD_CACHE_DIR="${INBOX_BLOOD_CACHE_DIR:-$WORK/blood-cache}"
  if ! "$BLOOD" load --stage-only . > "$WORK/logs/load.log" 2>&1; then
    if grep -q 'cannot replace an existing head with unchecked changes' "$WORK/logs/load.log"; then
      "$BLOOD" load . >> "$WORK/logs/load.log" 2>&1
    else
      tail -n 30 "$WORK/logs/load.log" >&2
      die "blood load failed (see $WORK/logs/load.log)"
    fi
  fi
  say "building blooddrop.inbox.main with static OpenSSL $OPENSSL_UPSTREAM_VERSION"
  "$BLOOD" build blooddrop.inbox.main -o "$BUILT_DIR/blooddrop-inbox"
) > "$BUILD_LOG" 2>&1 || {
  tail -n 40 "$BUILD_LOG" >&2
  die "Inbox build failed (see $BUILD_LOG)"
}
grep -q '^ok: built blooddrop.inbox.main' "$BUILD_LOG" || {
  tail -n 30 "$BUILD_LOG" >&2
  die "build log lacks success line (see $BUILD_LOG)"
}
[ -x "$BUILT_DIR/blooddrop-inbox" ] || die "Inbox binary was not produced"

# --- 6. ELF regression gate and output -------------------------------------
"$SCRIPT_DIR/check-elf.sh" "$BUILT_DIR/blooddrop-inbox" "$MAX_GLIBC" "$MACHINE" | tee "$WORK/logs/elf-gate.log"

install -m 0755 "$BUILT_DIR/blooddrop-inbox" "$OUT/blooddrop-inbox"
version="$("$OUT/blooddrop-inbox" --version)"
case "$version" in
  blooddrop-inbox\ [0-9]*.[0-9]*.[0-9]*) ;;
  *) die "unexpected --version output: $version" ;;
esac
"$OUT/blooddrop-inbox" phone-page > "$OUT/inbox.html"
[ -s "$OUT/inbox.html" ] || die "phone page output is empty"
say "receiver: $version ($(wc -c < "$OUT/blooddrop-inbox" | tr -d ' ') bytes), phone page $(wc -c < "$OUT/inbox.html" | tr -d ' ') bytes"

# License notices for the statically embedded libraries.
deb_copyright() {
  local deb=$1 path=$2 dest=$3
  dpkg-deb --fsys-tarfile "$deb" | tar -xO "$path" > "$dest"
  [ -s "$dest" ] || die "missing copyright file $path in $(basename "$deb")"
}
deb_copyright "$OPENSSL_RUNTIME_DEB" ./usr/share/doc/libssl3t64/copyright "$OUT/licenses/OpenSSL.copyright"
deb_copyright "$ZLIB_DEV_DEB" ./usr/share/doc/zlib1g-dev/copyright "$OUT/licenses/zlib.copyright"
deb_copyright "$ZSTD_DEV_DEB" ./usr/share/doc/libzstd-dev/copyright "$OUT/licenses/libzstd.copyright"
if [ -f /usr/share/common-licenses/Apache-2.0 ]; then
  install -m 0644 /usr/share/common-licenses/Apache-2.0 "$OUT/licenses/Apache-2.0.txt"
fi

cat > "$OUT/SOURCES.txt" <<EOF
BloodDrop Linux Inbox static-OpenSSL inputs
Built on Ubuntu 24.04 ARM64 (dynamic dependency limit GLIBC_$MAX_GLIBC).

Blood compiler $BLOOD_VERSION linux-arm64
  $BLOOD_COMPILER_URL
  sha256 $BLOOD_COMPILER_SHA

Pinned Blood source $BLOOD_BASE
  $BLOOD_UPSTREAM
  patches: patches/zip.patch patches/workspace.patch patches/packages.patch (unchanged)

OpenSSL $OPENSSL_UPSTREAM_VERSION (Debian $OPENSSL_PKG_VERSION arm64)
  $OPENSSL_DEV_URL
  sha256 $OPENSSL_DEV_SHA
  $OPENSSL_RUNTIME_URL
  sha256 $OPENSSL_RUNTIME_SHA

zlib $ZLIB_PKG_VERSION (arm64, static archive for libcrypto.a)
  $ZLIB_DEV_URL
  sha256 $ZLIB_DEV_SHA

zstd $ZSTD_PKG_VERSION (arm64, static archive for libcrypto.a)
  $ZSTD_DEV_URL
  sha256 $ZSTD_DEV_SHA

No patches are applied to OpenSSL, zlib or zstd. The static libraries are
linked only into blooddrop-inbox. License and copyright files are in licenses/.
EOF

(
  cd "$OUT"
  sha256sum blooddrop-inbox > blooddrop-inbox.sha256
  sha256sum -c blooddrop-inbox.sha256
)
say "output: $OUT/blooddrop-inbox sha256=$(sha256sum "$OUT/blooddrop-inbox" | awk '{print $1}')"
say "OK"
