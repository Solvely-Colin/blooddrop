# Linux Inbox packaging

This directory builds the Ubuntu 24.04 ARM64 Linux Inbox receiver so it runs on
a stock system without an OpenSSL upgrade.

## Root cause

The pinned DTLS adapter uses `BIO_s_dgram_mem`, which first became available in
OpenSSL 3.2. The v0.29.0 Linux ARM64 receiver was linked dynamically against
the Ubuntu 26.04 OpenSSL 3.5 shared libraries, so its ELF version requirements
included `OPENSSL_3.2.0` and its `DT_NEEDED` entries included `libssl.so.3` and
`libcrypto.so.3`. Ubuntu 24.04 ships OpenSSL 3.0.13, so the receiver refused to
start there. The shipped `blooddrop-signal` binary did not have this dependency.

## Fix

Only `blooddrop.inbox.main` is built with a Clang wrapper that resolves
OpenSSL to static archives extracted from maintained Debian 13 (trixie) arm64
development packages:

| Component | Version | Archive | SHA-256 |
| --- | --- | --- | --- |
| OpenSSL development files | `3.5.10-1~deb13u1` | `https://security.debian.org/debian-security/pool/updates/main/o/openssl/libssl-dev_3.5.10-1~deb13u1_arm64.deb` | `78094590274cd032ec94fd46946ef69d4945bc43b7a001f5e22ae9ee67f3c4fc` |
| OpenSSL runtime/copyright | `3.5.10-1~deb13u1` | `https://security.debian.org/debian-security/pool/updates/main/o/openssl/libssl3t64_3.5.10-1~deb13u1_arm64.deb` | `4b4eaf64e5c5eccbbd561f30620f4e37e66b32de0cde5f90c7c44f5c2a42fc56` |
| zlib development files | `1.3.dfsg+really1.3.1-1+deb13u1` | `https://deb.debian.org/debian/pool/main/z/zlib/zlib1g-dev_1.3.dfsg+really1.3.1-1+deb13u1_arm64.deb` | `b8f6740af90accda9a571ae7f3e5b0a40a83c2e9d095f4cab56b92b8ae744757` |
| zstd development files | `1.5.7+dfsg-1+deb13u1` | `https://security.debian.org/debian-security/pool/updates/main/libz/libzstd/libzstd-dev_1.5.7+dfsg-1+deb13u1+deb13u1_arm64.deb` | `f24bbb15be4fe7092d4c872c3b2d157c06afe8428ef15db8169a5dcd625dcdff` |

Each build creates a fresh temporary directory with `mktemp -d` inside the
`--work` parent and removes only that directory on exit. No pre-existing
checkout is reused, and the script never runs `git reset`, `git clean`, or a
wildcard `safe.directory` override: it initializes and fetches the pinned Blood
workspace inside the fresh temporary directory. Unrelated files and directories
in the work parent are left untouched. The checksum-verified download cache in
`--work/cache` is preserved across builds.

The development packages are extracted into the private temporary directory;
nothing is installed on the host. Debian's static `libcrypto.a` references zlib and zstd,
and Blood's package link inputs name only `ssl` and `crypto`. The pinned
`pkg/dtls/openssl` package is left unchanged: the three regular archives
(`libcrypto.a`, `libz.a`, `libzstd.a`) are merged into one `libcrypto.a` in the
work directory so the existing link inputs resolve the dependencies. No patches
are applied to OpenSSL, zlib, zstd or the DTLS adapter. The source patches are
the same three pinned Blood patches used by the full build.

The build runs on Ubuntu 24.04 ARM64 (glibc 2.39) so the executable's dynamic
requirements stay at or below `GLIBC_2.39` and only `libc.so.6` and
`ld-linux-aarch64.so.1` are needed. The other BloodDrop targets and the
x86-64 installer keep their existing packaging.

## Build

### Directly on Ubuntu 24.04 ARM64

The script needs `clang`, `binutils`, `dpkg-dev`, `git`, `tar`, `ca-certificates`
and either `curl` or `wget`. Download cache and workspace stay under `--work`.

```bash
apps/blooddrop/inbox/packaging/build-linux-inbox.sh \
  --src . --out dist-inbox --work "$HOME/blooddrop-inbox-work"
```

Output in `dist-inbox/`:

- `blooddrop-inbox` — the receiver
- `inbox.html` — the matching phone page
- `blooddrop-inbox.sha256` — binary digest
- `SOURCES.txt` — exact input URLs, versions and SHA-256 digests
- `licenses/` — OpenSSL, zlib, zstd and Apache-2.0 notices (`OpenSSL.copyright`,
  `zlib.copyright`, `libzstd.copyright`, `Apache-2.0.txt`)

Copy `licenses/` (and `SOURCES.txt`) with the binary when redistributing the
receiver.

### In a container on an ARM64 Docker engine

For the dedicated local colima VM, from the repository root:

```bash
DOCKER_CONTEXT=colima-bdca3d apps/blooddrop/inbox/packaging/docker-build-linux-inbox.sh \
  --out "$PWD/build"
```

The wrapper requires an `aarch64` Docker engine, builds the Ubuntu 24.04 image
from `Dockerfile`, mounts the source read-only and writes the same outputs to
`--out`. The dedicated VM is only a builder; it does not modify the host
installation or run against production state. Its scratch directory is created
inside the mounted work parent and removed by the build's exit cleanup; the
download cache in `--work/cache` remains.

A rebuild from a fresh work directory produces the same binary digest as long
as the pinned compiler, archives and source overlay are unchanged.

## ELF regression gate

`check-elf.sh` is run automatically by `build-linux-inbox.sh` and can be run
directly in CI or before release:

```bash
apps/blooddrop/inbox/packaging/check-elf.sh dist-inbox/blooddrop-inbox 2.39 AArch64
```

It fails when any of these hold:

- the machine is not AArch64;
- `DT_NEEDED` contains anything except `libc.so.6` and `ld-linux-aarch64.so.1`
  (including `libssl` or `libcrypto`);
- `readelf -V` requires any `OPENSSL_*` symbol version;
- `nm -D --undefined-only` has unresolved OpenSSL symbols;
- the highest required `GLIBC_*` version exceeds `2.39`;
- the binary lacks an embedded `OpenSSL 3.5.*` version string;
- the binary has an `RPATH` or `RUNPATH`.

The released dynamic v0.29.0 ARM64 binary fails the gate with
`dynamic OpenSSL dependency: libssl.so.3` (its ELF also lists
`OPENSSL_3.2.0`). The static build reports `needed=libc.so.6
ld-linux-aarch64.so.1`, `max_glibc=2.38`, `openssl=OpenSSL 3.5.10 1 Dec 2026`.

## CI integration

`.github/workflows/community.yml` adds an `inbox-noble` job on
`ubuntu-24.04-arm`. It runs the packaging script, the ELF gate and a `--version`
/ `phone-page` smoke check, then uploads `inbox-linux-arm64`. The
`Linux-arm64` platform job explicitly installs that receiver with
`install -m 0755` into the kit (rather than relying on the downloaded file
mode), installs the matching phone page, includes `inbox-licenses/` (`licenses/`
and `SOURCES.txt`), and smoke-tests the installed receiver with `--version` and
`phone-page`. No other release artifact, tag, draft or publish step changes;
the workflow still does not publish.

## Updating the embedded OpenSSL

Update the version and SHA-256 constants at the top of
`build-linux-inbox.sh` to the desired maintained-distro security update, rebuild,
run the gate and record the new binary digest and notices. Do not update the
pinned Blood base or DTLS package as part of an OpenSSL-only packaging change.
