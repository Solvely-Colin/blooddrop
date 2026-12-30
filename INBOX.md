# Linux Inbox 0.29.1

Send from a browser to a Linux x86-64 or ARM64 machine. The receiver runs as an ordinary user. It writes one file at a time and verifies its size and SHA-256 before making the final name visible.

The packaged ARM64 receiver statically links OpenSSL 3.5, zlib and zstd and runs on stock Ubuntu 24.04 ARM64 (glibc 2.39 or newer) without a system OpenSSL upgrade. The x86-64 receiver and installer keep their dynamic OpenSSL 3.5 requirement. See [Linux Inbox packaging](apps/blooddrop/inbox/packaging/README.md).

Use [BUILD.md](https://github.com/Solvely-Colin/blooddrop/blob/main/BUILD.md) to create the receiver, pairing server, browser pages and optional installer. These examples start in the build output directory.

## Choose a mode

| Mode | Run | Network requirements |
| --- | --- | --- |
| Manual key | `./blooddrop-inbox serve` | Embedded site on loopback TCP 8787, direct UDP 8788 |
| QR | `./blooddrop-inbox pair phone` | Compatible companion, direct UDP on an ephemeral port, interactive terminal |

The companion configured by default is `https://blooddrop.app`. Its public Inbox page is unpublished for this release. Set `BLOOD_INBOX_SIGNAL` explicitly before using `pair` or the installer's `--pair` option to use your own signaling service. The manual-key mode runs independently.

## Manual key on the same machine

```bash
./blooddrop-inbox setup
./blooddrop-inbox serve
```

Run setup in a private terminal. With no existing enrollments it creates `first-device` and displays the key once. Repeating setup preserves existing devices. Keep the key out of URLs, command arguments, screenshots and logs.

Open [the local site](http://127.0.0.1:8787/) on the receiving machine. Enter the key and send a disposable file. Confirm the terminal reports successful verification and check the receiving directory. Press Ctrl+C to stop.

## Pair a phone

For two devices, choose a short HTTPS origin you control. Use the same canonical origin in both commands, without a path or trailing slash. Use at most 42 ASCII bytes including the scheme and any nondefault port. Serve the companion with a certificate trusted by the phone and the receiver.

On the machine running the HTTPS proxy, start the companion.

```bash
./blooddrop-signal inbox inbox.html 8789 --trusted-origin https://drop.example.org
```

Forward only `GET /inbox/`, `GET /inbox/protocol.txt` and `POST /api/pair` to `http://127.0.0.1:8789`. Keep the original Origin header and either the original Host or the exact loopback host and port. Preserve the security headers and response bytes. Disable redirects, script injection, caching and request-body logging. Restrict the service to intended clients. The receiver cannot navigate an interactive sign-in page.

On the receiving machine, replace the example origin and use a private UTF-8 terminal with ANSI colors, a monospace font and at least 50 columns by 26 rows.

```bash
BLOOD_INBOX_SIGNAL=https://drop.example.org ./blooddrop-inbox pair phone
```

1. Check the origin printed in the terminal before scanning. Anyone with a first-use QR can enroll a device and send files.
2. Scan the newest QR and start within three minutes. If nobody joins, the receiver can issue two replacement codes. Older codes expire independently.
3. Choose the files and tap **Pair & send**. The enrolled browser shows **Send to server** on later visits. Keep the tab open while the files transfer.
4. Wait for verification. You can send another batch in the same tab within three minutes. Press Ctrl+C to end the session.

A missing or incompatible protocol marker prevents QR display. For a local-only QR check, omit the proxy and run `./blooddrop-signal inbox inbox.html 8789`. Use this command in another terminal and open the invitation in a browser on the same host.

```bash
BLOOD_INBOX_SIGNAL=http://127.0.0.1:8789 BLOOD_INBOX_ADDRESS=127.0.0.1 ./blooddrop-inbox pair local
```

Only explicit loopback HTTP with a nondefault port is accepted for local testing. A phone cannot reach the server using the phone's loopback address. HTTPS pairing uses Cloudflare STUN for address discovery. Self-hosting the companion keeps pairing messages at your chosen origin. See [network behavior](https://github.com/Solvely-Colin/blooddrop/blob/main/SELF-HOSTING.md#network-behavior) for the separate discovery traffic.

## Storage and recovery

The default directories are `~/.local/share/blooddrop-inbox/state` for device keys and `~/.local/share/blooddrop-inbox/incoming` for files. The receiver creates them when needed. Both must be private, owned by the receiving user and have mode `0700`. A custom location must already exist. Use a local filesystem supporting hard links, file locks and directory synchronization.

| Environment setting | Purpose |
| --- | --- |
| `BLOOD_INBOX_STATE` | Separate private directory for keys |
| `BLOOD_INBOX_DIR` | Separate private destination for files and hidden partials |
| `BLOOD_INBOX_MAX_BYTES` | Positive per-file ceiling in bytes |
| `BLOOD_INBOX_SIGNAL` | Exact companion origin for QR mode |
| `BLOOD_INBOX_ADDRESS` | A local IPv4 address if automatic routing picks the wrong interface |

Use a disk quota to bound total usage. Keep symlinks out of directory paths. Keep other writers and media indexing tools away from partial files. A conflicting destination name stops the transfer. A verified duplicate needs no retransmission.

If the connection drops, leave the phone tab open for one automatic reconnect attempt. After a second interruption, start a fresh pairing and select the same unchanged file in the enrolled browser. The receiver rehashes the saved prefix before resuming. If the final receipt is missing, inspect the destination before retrying. Stop the receiver before removing abandoned partials.

## Device access

Use one label per device. Labels contain 1 to 32 lowercase ASCII letters, digits or hyphens.

```bash
./blooddrop-inbox devices
./blooddrop-inbox trust tablet
./blooddrop-inbox revoke tablet
```

`trust` creates a manual key and prints it once. QR enrollment instead binds the label when an authenticated offer is accepted. Clearing browser storage, changing origin or losing the initial answer can leave a label enrolled without a usable key on the phone. Check `devices` and revoke that label before pairing a replacement. Forgetting a browser key does not revoke the server's copy. Revocation cannot recall files already delivered.

## Install and upgrade

The supplied binary runs in place on both Linux architectures. The installer is for x86-64 only. If you have the x86-64 release archive, verify the included install.sh before using it. On ARM64, use the binary directly. To create your own x86-64 installer from a trusted executable, follow the packaging steps in [BUILD.md](https://github.com/Solvely-Colin/blooddrop/blob/v0.29.0/BUILD.md#packaging-notices).

```bash
bash -n install.sh
bash ./install.sh --setup
```

The installer includes the native executable. It checks for corruption and runs a version check before updating `~/.local/bin/blooddrop-inbox`. Verify provenance separately. A checksum inside a script cannot authenticate its publisher. The installer needs Bash 4+, coreutils and `flock` from util-linux. It runs without sudo and does not edit shell profiles or start a background service.

After an interrupted update, rerun the same verified installer. It checks both the previous and incoming executable during replacement. Wait for other installs to finish if the directory is locked. Leave unexpected files and the checksum record intact and investigate before retrying. The receiver needs read and traverse permission on the directories leading to its private state and incoming folder.

To upgrade, finish transfers and stop the receiver. Back up the private state securely. On x86-64, verify the next release installer or regenerate it from a trusted build. On ARM64, extract the new kit into a fresh directory and run the new binary using your existing private directories. For managed x86-64 installations, run `bash ./install.sh` as the same user and check `~/.local/bin/blooddrop-inbox --version`. A managed upgrade preserves device keys, files and partials. The installer refuses to replace an unmanaged or modified executable. Keep installation methods separate.

For immediate pairing with your own companion, use `BLOOD_INBOX_SIGNAL=https://drop.example.org bash ./install.sh --pair` in a private terminal. If the companion is unavailable, the executable remains installed. Use `~/.local/bin/blooddrop-inbox setup` for manual enrollment. See the [Docker guide](https://github.com/Solvely-Colin/blooddrop/blob/main/apps/blooddrop/docker/README.md) for an isolated container build.
