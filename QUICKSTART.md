# BloodDrop Community

Run the pairing server on a computer you control. Send and receive in a browser. This build is experimental and unsigned. Verify your archive against the release checksums before extracting it into a fresh folder. Keep the page, server, license and notices together.

## Start on one computer

Open a terminal in the extracted folder. Choose the command for your computer and leave the terminal open.

**Windows x64** uses PowerShell and requires the Microsoft Visual C++ x64 runtime.

```powershell
.\blooddrop-signal.exe index.html 8787
```

**Linux x86-64 or ARM64 and Apple Silicon macOS** use a terminal.

```sh
./blooddrop-signal index.html 8787
```

1. Open [the local app](http://127.0.0.1:8787/) in two tabs on this computer. Leave **Connect across networks** off for this test.
2. Choose **Test the connection with 4 MiB** in the first tab. Copy its invitation. In the second, choose **Receive**, paste the invitation and choose **Connect**.
3. Compare all eight digits. If any differ, cancel. Otherwise confirm the match in the first tab and accept the file in the second.
4. Wait for verification and save the file. Press Ctrl+C in the server terminal when you finish.

## Connect a second device

The local address refers to the device you open it on. To use the app from another device, serve it on a private HTTPS origin you control. Follow the [self-hosting guide](https://github.com/Solvely-Colin/blooddrop/blob/main/SELF-HOSTING.md). Neither a cloud account nor a relay is required. Some networks block direct connections.

**Auto Sync** sends changes one way. Choose a dedicated source folder on a desktop browser that supports directory access. The receiver can accept a single batch or allow subsequent updates. Keep both pages open. Choose **Check contents & sync** for edits that keep the original file size and modification time.

## Linux Inbox

Linux kits also contain the headless receiver and phone page. Read INBOX.md before pairing. For QR mode you must supply your own trusted companion origin through `BLOOD_INBOX_SIGNAL`. The public project site does not accept files or handle pairing. The installer targets Linux x86-64 only. ARM64 uses the supplied native binary directly. The x86-64 Inbox needs compatible OpenSSL 3.5 shared libraries. The ARM64 Inbox includes OpenSSL and needs glibc 2.38 or later.

BloodDrop is provided as is, without individual technical support. Use [Issues](https://github.com/Solvely-Colin/blooddrop/issues) for ordinary bugs. See SECURITY.md for private reporting. Never post invitations, keys or files.
