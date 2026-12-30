#!/usr/bin/env bash
# ELF regression gate for packaged Linux Inbox executables.
#
# Usage: check-elf.sh <binary> [max-glibc] [machine]
# Defaults: max-glibc=2.39, machine=AArch64
#
# The receiver must run on stock Ubuntu 24.04 ARM64 without a system OpenSSL
# upgrade. It may link only the dynamic C runtime and loader, must not import
# OPENSSL_* versioned symbols, and must carry static OpenSSL 3.5.
set -euo pipefail

bin=${1:?usage: check-elf.sh <binary> [max-glibc] [machine]}
max_glibc=${2:-2.39}
want_machine=${3:-AArch64}

die() { printf 'check-elf: FAIL: %s\n' "$*" >&2; exit 1; }

[ -f "$bin" ] || die "not a file: $bin"
for tool in readelf nm strings sort; do
  command -v "$tool" >/dev/null 2>&1 || die "missing tool: $tool"
done

machine=$(readelf -h "$bin" | awk -F: '/Machine:/ {gsub(/^[ \t]+/, "", $2); print $2}')
[ "$machine" = "$want_machine" ] || die "machine is '$machine', expected '$want_machine'"

# 1. Only the dynamic C runtime and loader may be required.
needed=$(readelf -d "$bin" | sed -n 's/.*(NEEDED).*\[\(.*\)\].*/\1/p')
printf '%s\n' "$needed" | grep -q '^libc\.so\.6$' || die "binary does not dynamically link libc.so.6"
while IFS= read -r lib; do
  [ -n "$lib" ] || continue
  case "$lib" in
    libc.so.6|ld-linux-aarch64.so.1) ;;
    libssl*|libcrypto*) die "dynamic OpenSSL dependency: $lib" ;;
    *) die "unexpected shared library dependency: $lib" ;;
  esac
done <<< "$needed"

# 2. No dynamic OpenSSL version requirements (the released binary required OPENSSL_3.2.0).
version_info=$(readelf -V "$bin")
if printf '%s\n' "$version_info" | grep -q 'OPENSSL_'; then
  die "binary requires dynamic OPENSSL_* symbols: $(printf '%s\n' "$version_info" | grep -o 'OPENSSL_[0-9.]*' | sort -u | tr '\n' ' ')"
fi

# 3. No unresolved dynamic OpenSSL references.
undefined=$(nm -D --undefined-only "$bin" || true)
if printf '%s\n' "$undefined" | grep -Eq ' (BIO_|SSL_|TLS_|EVP_|X509_|OPENSSL_|CRYPTO_)'; then
  die "binary has undefined dynamic OpenSSL symbols"
fi

# 4. Keep required glibc symbols at or below the stock Ubuntu 24.04 version (2.39).
glibc_versions=$(printf '%s\n' "$version_info" | grep -o 'GLIBC_[0-9][0-9.]*' | sed 's/^GLIBC_//' | sort -Vu)
[ -n "$glibc_versions" ] || die "no GLIBC version requirements found"
max_required=$(printf '%s\n' "$glibc_versions" | tail -n 1)
if [ "$(printf '%s\n%s\n' "$max_glibc" "$max_required" | sort -V | tail -n 1)" != "$max_glibc" ]; then
  die "requires GLIBC_$max_required, exceeds maximum GLIBC_$max_glibc"
fi

# 5. Static OpenSSL 3.5 must actually be embedded.
marker=$(strings "$bin" | awk '/^OpenSSL 3\.5\.[0-9]+/ && !found {print; found=1}')
[ -n "$marker" ] || die "no embedded OpenSSL 3.5 version string"

# 6. No build-tree RPATH/RUNPATH.
dynamic=$(readelf -d "$bin")
if printf '%s\n' "$dynamic" | grep -Eq '\((RPATH|RUNPATH)\)'; then
  die "binary contains an RPATH/RUNPATH"
fi

printf 'check-elf: OK %s (%s)\n' "$bin" "$machine"
printf 'check-elf: needed=%s\n' "$(printf '%s' "$needed" | tr '\n' ' ')"
printf 'check-elf: max_glibc=%s (limit %s)\n' "$max_required" "$max_glibc"
printf 'check-elf: openssl=%s\n' "$marker"
