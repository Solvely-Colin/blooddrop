[![BloodDrop — Just hand it over. A red courier runs with a folder.](https://blooddrop.app/art/blooddrop.gif)](https://blooddrop.app/)

# BloodDrop Community

**[Download v0.29.1](https://github.com/Solvely-Colin/blooddrop/releases/tag/v0.29.1)** · [Setup guide](https://blooddrop.app/help/) · [Watch Special Delivery](https://blooddrop.app/#film) · [About the project](https://blooddrop.app/about/)

Move files directly between two browsers, or send them from a phone to a Linux inbox. You run the pairing service. The service passes temporary connection messages between devices. File bytes travel over an encrypted WebRTC data channel, and the receiver verifies the complete file with SHA-256.

**Experimental · MIT software · Windows x64, macOS on Apple Silicon, Linux x86-64 and ARM64**

Community includes one-way Auto Sync on your own server. You do not need a license key, a subscription or a hosted BloodDrop account. You supply the infrastructure. Start with a small test file and keep both devices online.

Automatic sync compares size and modification time. If an edit preserves both, choose **Check contents & sync** to read the whole folder and send changed files. See [Auto Sync](SELF-HOSTING.md#auto-sync) for the cost and limits.

| Goal | Start here | What stays running |
| --- | --- | --- |
| Send a file or folder between browsers | [Browser quickstart](#send-a-test-file-between-two-tabs) | Two browser tabs and your pairing service |
| Watch a folder for new versions | [One-way Auto Sync](SELF-HOSTING.md#auto-sync) | A supported desktop browser with a folder picker and a receiving tab |
| Save files directly to a Linux machine | [Inbox quickstart](#receive-on-linux) | A terminal receiver with a private destination |

Both peers must be online with a direct network path. There is no file relay, offline delivery queue or cloud copy. Restrictive networks can prevent a connection.

## Get started

Choose the archive for the computer running the pairing server.

- [Windows x64 ZIP](https://github.com/Solvely-Colin/blooddrop/releases/download/v0.29.1/BloodDrop-Windows-x64.zip)
- [macOS for Apple Silicon](https://github.com/Solvely-Colin/blooddrop/releases/download/v0.29.1/BloodDrop-macOS-arm64.tar.gz)
- [Linux x86-64 with Inbox](https://github.com/Solvely-Colin/blooddrop/releases/download/v0.29.1/BloodDrop-Linux-x86_64.tar.gz)
- [Linux ARM64 with Inbox](https://github.com/Solvely-Colin/blooddrop/releases/download/v0.29.1/BloodDrop-Linux-arm64.tar.gz)

Verify the [checksums](https://github.com/Solvely-Colin/blooddrop/releases/download/v0.29.1/SHA256SUMS) before extracting. The releases are experimental and unsigned.

On Windows, run `.\blooddrop-signal.exe index.html 8787` in the extracted desktop folder. On Linux and macOS use the command below. Phones and tablets use a browser through your own HTTPS origin. Then [try two tabs](#send-a-test-file-between-two-tabs). For a headless server follow the [Inbox instructions](INBOX.md). The one-command installer is for Linux x86-64 only. On ARM64 run the included binary directly.

## Build once

Use Linux x86-64, Blood 0.0.25, Clang and OpenSSL 3.5. Follow [Build and test](BUILD.md) to combine this source tree with the pinned Blood revision. The commands below assume you are in the directory containing the generated executables and pages.

This repository contains source, patches and attributed browser dependencies. It does not ship signed binaries or require a package registry account.

## Send a test file between two tabs

```bash
./blooddrop-signal index.html 8787
```

1. Open [the local app](http://127.0.0.1:8787/) in two tabs on the same machine. Keep **Connect across networks** off.
2. In the first tab, select **Test the connection with 4 MiB**. This generates a sample file in memory.
3. In the second tab, choose **Receive**, paste the sender's invitation and choose **Connect**.
4. Compare all eight digits. If they match, confirm on the sender. Review the file on the receiver and accept it.
5. Wait for verification and save the received file. Press Ctrl+C in the server terminal when finished.

If the browser reports that it is offline, exchange the two longer manual codes instead. The receiver supplies the first code and the sender returns an answer. Compare all eight digits and accept only the expected sample. Auto Sync needs the pairing service and an online browser.

A phone's loopback address refers to the phone itself. See [Self-hosting](SELF-HOSTING.md) to connect two devices through your own HTTPS origin.

## Receive on Linux

Stop the previous browser demo first. In a private terminal, as a regular user, run the following.

```bash
./blooddrop-inbox --version
./blooddrop-inbox setup
./blooddrop-inbox serve
```

Open [the local inbox](http://127.0.0.1:8787/) on this Linux machine. Use the device key that setup displayed once. Send a small test file and check `~/.local/share/blooddrop-inbox/incoming/`. This path needs no internet pairing service.

For a phone, [run an Inbox companion](INBOX.md#pair-a-phone) and set `BLOOD_INBOX_SIGNAL` to its trusted HTTPS origin before running `pair`. Bare `pair` defaults to `https://blooddrop.app`. The public companion is unpublished for this release. You can use the local or self-hosted paths independently.

## Privacy and reporting

- Treat invitations, setup keys and terminal QR codes as credentials. Share them only with the intended device.
- Running your own companion keeps signaling under your control. HTTPS phone pairing and optional cross-network browser discovery use a public STUN service. See [network behavior](SELF-HOSTING.md#network-behavior).
- Treat an incoming file as untrusted even after verification. Blood is pre-alpha. The native transport and its dependencies still need specialist review.
- Community is provided as is, with no individual technical support, promised response time or guaranteed fix. Use [GitHub Issues for bugs and feature requests](CONTRIBUTING.md#report-a-bug-or-request-a-feature). Read [security reporting](SECURITY.md) before disclosing a security concern.
- [Linux installation and upgrades](INBOX.md#install-and-upgrade) · [Docker](apps/blooddrop/docker/README.md) · [Contributing](CONTRIBUTING.md)

## Support development

If BloodDrop saves you time, you can [support Colin’s open-source projects on GitHub Sponsors](https://github.com/sponsors/Solvely-Colin). All features are free. A sponsorship is optional and includes no technical support or priority access.

## License

See the [MIT license](LICENSE), [third-party notices and browser bundle recipes](notices/README.md), [illustration notes](notices/ARTWORK.md) and the [pinned Blood license](notices/LICENSE). Retain applicable notices when redistributing source or generated artifacts.
