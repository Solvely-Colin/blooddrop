# Build BloodDrop Community 0.29.0

This tree contains the application sources, new Blood packages and three patches to existing upstream files. Use a clean Linux x86-64 environment for the full build.

## Prerequisites

- Blood 0.0.25 on PATH, Clang, Git, Bash 4+ and coreutils. The optional installer uses `flock` from util-linux.
- A maintained OpenSSL 3.5 development installation with matching runtime libraries. The native build links `ssl` and `crypto`. See [the DTLS adapter](pkg/dtls/openssl/README.md). The released Ubuntu 24.04 ARM64 Inbox instead embeds static OpenSSL 3.5 from maintained distro development archives; see [Linux Inbox packaging](apps/blooddrop/inbox/packaging/README.md).
- A current system CA bundle for HTTPS signaling. A container also needs working resolver configuration.
- A private, writable build directory. Do not put keys or incoming media in this tree.

The reference build used Ubuntu 26.04.1 x86-64 and Clang 21.1.8. The standard build uses the reviewed embedded browser module. Rebuilding that module separately requires LLVM `wasm-ld`. The [platform matrix](RELEASING.md#platforms) describes the desktop kits and the shared page.

## Prepare the workspace

Run these commands from the root of this repository. The clone is the only step below that needs a network connection. For an offline build, put a trusted local Git checkout of the pinned Blood source at `blood/` and skip the clone. Use a fresh directory each time.

```bash
set -euo pipefail
git clone https://github.com/anomalyco/blood.git blood
base=e37f4ce076ad2858602d47cb2320f232ef2f3a62
git -C blood checkout --detach "$base"
test "$(git -C blood rev-parse HEAD)" = "$base"
test -z "$(git -C blood status --porcelain)"
git -C blood apply --check --whitespace=error-all ../patches/zip.patch ../patches/workspace.patch ../patches/packages.patch
git -C blood apply ../patches/zip.patch ../patches/workspace.patch ../patches/packages.patch
cp -R apps/. blood/apps/
cp -R pkg/. blood/pkg/
cd blood
export BLOOD_CPU=generic
blood load --stage-only .
```

The ZIP patch adds the stored-entry streaming writer. The workspace patch registers nested packages. The package patch updates the index, both generated catalogs, the guide and the TLS search test. The overlay supplies the community entry points, data-channel stack and HTTP TLS adapter. Keep this build separate from any checkout used to develop Blood itself.

## Verify and build

Continue from `blood/` in the same shell. Stop if a command fails.

```bash
scope=(apps/blooddrop/ apps/blooddrop-signal/ pkg/qr/
       pkg/http/h1/client_provider.blood pkg/http/h1/client_provider_tests.blood
       pkg/zip/ pkg/dtls/ pkg/ice/ pkg/stun/ pkg/webrtc/ pkg/sctp/)
blood test apps/bdev/skill/packages_tests.blood -k 'gen-packages matches'
blood test compiler/drive/packages/search_tests.blood
blood test "${scope[@]}"
blood check "${scope[@]}"
blood lint "${scope[@]}"

blood build blooddrop.community.main -o ../blooddrop-community
blood build blooddrop.signal.community.main -o ../blooddrop-signal
blood build blooddrop.inbox.main -o ../blooddrop-inbox
blood build blooddrop.installer.main -o ../blooddrop-installer
cd ..
./blooddrop-inbox --version
./blooddrop-community > index.html
./blooddrop-inbox phone-page > inbox.html
```

Check for `blooddrop-inbox 0.29.0`. For a local smoke test, run `./blooddrop-signal index.html 8787` and follow the [two-tab test](README.md#send-a-test-file-between-two-tabs). The separate command `./blooddrop-signal inbox inbox.html 8789` starts the [Inbox companion](INBOX.md#pair-a-phone). Both listeners bind to loopback.

## Optional outputs

Generate a self-contained Bash installer for your own verified native build.

```bash
./blooddrop-installer blooddrop-inbox > install.sh
bash -n install.sh
sha256sum blooddrop-inbox blooddrop-signal index.html inbox.html install.sh
```

Follow [installation and upgrades](INBOX.md#install-and-upgrade) before running a generated installer. For a local container, run the [Docker build recipe](apps/blooddrop/docker/README.md) from the patched `blood/` workspace. Copy its runtime license notices whenever you distribute that image.

For browser-module verification, follow the [asset recipes and expected digests](notices/README.md). The browser app and the phone page each contain their scripts and styles. Generate both pages and their server from the same revision.

## Packaging notices

The patched workspace's `blood/LICENSE` covers upstream Blood. Use the combined [project license](LICENSE) for the package and keep the entire [notices directory](notices/README.md), including the artwork terms and both font licenses. The packaged ARM64 Inbox additionally carries `inbox-licenses/` with the OpenSSL, zlib, zstd and Apache-2.0 notices and `SOURCES.txt`; see [Linux Inbox packaging](apps/blooddrop/inbox/packaging/README.md). For a standalone Linux x86-64 installer, include the notices as comments before the payload. Run from the community root with a freshly built installer generator and receiver.

```bash
./blooddrop-installer blooddrop-inbox > install.raw.sh
{
  head -n 1 install.raw.sh
  printf '# BloodDrop Community and Blood\n'
  awk '{print length($0) ? "# " $0 : "#"}' LICENSE
  for notice in notices/{noble-hashes-LICENSE.txt,qr-LICENSE.txt,OFL-Bricolage.txt,OFL-Sansita.txt,ARTWORK.md}; do
    printf '#\n# %s\n' "$notice"
    awk '{print length($0) ? "# " $0 : "#"}' "$notice"
  done
  printf '#\n'
  tail -n +2 install.raw.sh
} > install.sh
bash -n install.sh
sha256sum install.sh
```
