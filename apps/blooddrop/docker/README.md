# Build a local BloodDrop inbox image

This recipe targets **Linux amd64** with Docker Engine on the same machine. It packages the headless receiver and embedded sender page. There is no separate HTML bundle or remote image pull.

Use a trusted copy of this source tree, Blood, Clang, the development files for [OpenSSL 3.5](../../../pkg/dtls/openssl/README.md), Ubuntu's `ca-certificates` package and Docker. The commands below use Bash and Ubuntu 26.04 paths. They assume the OpenSSL headers, linker inputs and runtime libraries match. For a private Ubuntu SDK, configure the compiler and set `ssl_prefix` to the SDK's `usr` directory before building.

## Stage and build

Run from the patched Blood workspace inside the community checkout. Its parent contains the project license and browser notices. For a separate development checkout, set `community` to the matching community tree before staging. Check that Docker is using your intended local socket before continuing. Keep the temporary staging directory separate from any device state or media directory.

```bash
(
  set -euo pipefail
  test "$(uname -m)" = x86_64
  test -z "${DOCKER_HOST:-}"
  test "$(docker context inspect --format '{{.Endpoints.docker.Host}}')" = unix:///var/run/docker.sock
  stage=$(mktemp -d)
  printf 'Staging in %s\n' "$stage"
  ssl_prefix=${ssl_prefix:-/usr}
  sdk_lib="$ssl_prefix/lib/x86_64-linux-gnu"
  BLOOD_CPU=generic blood build blooddrop.inbox.main -o "$stage/blooddrop-inbox"
  chmod 0555 "$stage/blooddrop-inbox"
  install -m 0644 apps/blooddrop/docker/{Dockerfile,.dockerignore} "$stage/"
  mkdir -m 0755 "$stage"/{runtime,notices,empty}
  mkdir -m 0700 "$stage"/empty/{state,incoming}
  install -m 0555 /lib64/ld-linux-x86-64.so.2 "$stage/runtime/"
  install -m 0444 /usr/lib/x86_64-linux-gnu/{libc.so.6,libz.so.1,libzstd.so.1} \
    "$sdk_lib"/{libssl.so.3,libcrypto.so.3} "$stage/runtime/"
  test -z "$(dpkg --verify ca-certificates)"
  awk '/^mozilla\// {print "/usr/share/ca-certificates/" $0}' /etc/ca-certificates.conf |
    grep -Fx -f <(dpkg-query -L ca-certificates) |
    while IFS= read -r cert; do cat "$cert"; done > "$stage/runtime/ca-certificates.crt"
  test -s "$stage/runtime/ca-certificates.crt"
  chmod 0444 "$stage/runtime/ca-certificates.crt"
  community=${community:-..}
  install -m 0444 "$community/LICENSE" "$community/notices/"{noble-hashes-LICENSE.txt,qr-LICENSE.txt,OFL-Bricolage.txt,OFL-Sansita.txt,ARTWORK.md} THIRD-PARTY-NOTICES.md UNICODE-LICENSE.txt "$stage/notices/"
  install -m 0444 LICENSE "$stage/notices/Blood-LICENSE.txt"
  install -m 0444 "$ssl_prefix/share/doc/libssl3t64/copyright" "$stage/notices/libssl3t64.copyright"
  for pkg in libc6 zlib1g libzstd1 ca-certificates; do
    install -m 0444 "/usr/share/doc/$pkg/copyright" "$stage/notices/$pkg.copyright"
  done
  install -m 0444 /usr/share/common-licenses/{Apache-2.0,LGPL-2.1,LGPL-2,LGPL-3,GPL-1,GPL-2,GPL-3,Artistic,GFDL-1.3,MPL-2.0} "$stage/notices/"
  cd "$stage"
  LD_LIBRARY_PATH="$stage/runtime" ldd ./blooddrop-inbox
  sha256sum blooddrop-inbox runtime/*
  docker build --network=none --pull=false -t blooddrop-inbox:local .
  docker image inspect --format '{{.Id}}' blooddrop-inbox:local
)
```

The image starts from `scratch`. Review the `ldd` output for missing or additional libraries before use. Record the binary and library hashes with the image ID. Rebuild after OpenSSL and CA updates. The recipe includes enabled Mozilla roots shipped by Ubuntu and omits locally added certificates. Docker supplies the resolver configuration at runtime. The local tag can change on rebuild.

## Prepare private storage

Two named volumes persist when the container exits. The image sets `BLOOD_INBOX_STATE=/state` and `BLOOD_INBOX_DIR=/incoming`. Use dedicated empty volumes on first setup. Docker initializes them with mode `0700` owned by UID and GID `65532`. Keep `/state` private. It contains device credentials. Keep `/incoming` separate and writable by this receiver alone. It holds completed files and hidden partial transfers.

```bash
image=$(docker image inspect --format '{{.Id}}' blooddrop-inbox:local)
opts=(--rm --pull=never --read-only --cap-drop=ALL --security-opt=no-new-privileges --log-driver=none
      -v blooddrop_state:/state -v blooddrop_incoming:/incoming)
docker run "${opts[@]}" --network=none "$image" --version
```

## Pair by QR

Use a private interactive terminal and keep the same shell for the commands below. This release has no public Inbox companion. Start your own compatible HTTPS companion and replace the example with its exact origin each time. Without an override, pairing contacts `https://blooddrop.app`. For a local test without a companion, use [manual enrollment](#enroll-manually-for-the-embedded-site).

```bash
docker run "${opts[@]}" -it --network=host -e BLOOD_INBOX_SIGNAL=https://drop.example.org "$image" pair phone
```

Scan the QR with the intended device. Keep the terminal and QR private. This mode requires DNS, outbound HTTPS and direct UDP connectivity. It uses an ephemeral UDP port and may use STUN for address discovery. No relay, reverse proxy or Docker port publishing is required for QR pairing. Host networking shares the Linux host's network namespace. To withdraw access later, use `docker run "${opts[@]}" --network=none "$image" revoke phone`.

An unused QR refreshes twice at three-minute intervals. Scan only the latest code. Keep the phone tab open during a transfer. After authentication, one interrupted connection per file can retry without another scan. If you stop, rerun the command with the same volumes and device label to resume.

## Enroll manually for the embedded site

```bash
docker run "${opts[@]}" --network=none "$image" setup
docker run "${opts[@]}" --network=none "$image" devices
```

Run `setup` in a private terminal. With no enrollments it creates `first-device` and prints its key once. Repeating setup preserves existing devices. Keep keys out of command arguments, URLs, shell history, logs and screenshots. For another device, replace `setup` with `trust phone`. Use one label per device, with up to 32 lowercase ASCII letters, digits or hyphens. To retire an enrollment, run `docker run "${opts[@]}" --network=none "$image" revoke first-device` in the same shell.

## Receive files through the embedded site

Keep using that shell so the image ID and volume options stay the same. Start one receiver per pair of volumes.

```bash
docker run "${opts[@]}" --network=host "$image" serve
```

Open [the local inbox](http://127.0.0.1:8787/) on the same Linux host. The default binds both HTTP and direct WebRTC to loopback. Host networking shares the host's network namespace. No Docker port publishing is needed. Use `-e BLOOD_INBOX_MAX_BYTES=1073741824` before `"$image"` to set an example 1 GiB per-file limit. Set a separate storage quota to bound total use.

For another device, first configure a trusted, access-controlled HTTPS proxy to `http://127.0.0.1:8787`. Preserve the browser's Origin and pass the public Host or the exact upstream Host. Stop the loopback receiver and replace the example address and origin below with the receiver's reachable local IPv4 address and the proxy's exact HTTPS origin.

```bash
docker run "${opts[@]}" --network=host "$image" serve 192.168.1.23 https://inbox.example.org
```

The HTTP listener stays on loopback. Restrict UDP 8788 on the chosen interface to intended peers. The proxy handles the page and signaling only. Direct UDP reachability is required for the file transfer. The `serve` command uses no public STUN service or paid relay.
