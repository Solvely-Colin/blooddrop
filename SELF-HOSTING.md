# Connect two browsers

Start with [the local two-tab test](README.md#send-a-test-file-between-two-tabs). For separate devices, serve the same generated page to both browsers on a dedicated HTTPS origin you control.

## Serve the pairing page

Replace the example origin with your own lower-case HTTPS origin. It can include a nondefault port. Omit paths, credentials, query strings, fragments and trailing slashes.

```bash
./blooddrop-signal index.html 8787 --trusted-origin https://drop.example.org
```

The listener stays on `127.0.0.1:8787`. Configure an access-controlled reverse proxy on that host.

| Request | Destination |
| --- | --- |
| `GET /` | The generated browser app |
| `POST /api/pair` | Temporary pairing messages |

Forward only those routes to `http://127.0.0.1:8787`. Preserve the browser's Origin header. Forward the public Host or rewrite it to the exact upstream host and port. Keep the response security headers. Disable caching, HTML rewriting, script injection and request-body logging. Limit who can reach the service. The origin check alone does not authenticate users.

Open your HTTPS address on both devices. Invitations from another origin are rejected. Check the eight digits over a trusted channel before confirming. Sender confirmation shares file details with the peer. The receiver reviews the offer before accepting bytes.

Use the separate [Inbox companion mode](INBOX.md#pair-a-phone) for a Linux destination. If you run both at once, give them different loopback ports and dedicated origins.

## Network behavior

The pairing service keeps temporary rooms in memory for up to three minutes. Restarting it clears pending rooms. Established data channels may keep working, but recovery can require a new invitation.

In the browser app, cross-network discovery starts off. Turn **Connect across networks** on at both ends before pairing if you want public address discovery. Switching to manual pairing keeps the current setting. The browser app and HTTPS phone pairing use `stun.cloudflare.com:3478` for this discovery. The service can observe the source network address. A peer can learn network addresses through connection setup.

HTTPS protects the page and signaling transport. The host that serves the JavaScript is a trusted party. A reverse proxy does not carry the WebRTC file stream or make direct UDP reachable. If a direct route fails, try the same Wi-Fi network or a routed private network. Some guest networks isolate devices.

## Auto Sync

On a desktop browser with a directory picker, choose **Auto Sync**, select a dedicated source folder and review its contents before pairing. Keep both tabs open and the devices awake. The receiver chooses whether to receive the current batch once or allow subsequent updates. Test first with a folder containing only disposable files.

- **Sync to folder** needs write permission. Select a destination outside the source and outside any folders mirrored into it. The receiver stores new versions separately.
- **Sync in this tab** works without a writable folder, including on supported phones. Save the copies you want before closing the tab. Stop sync to prepare a combined ZIP.
- Ongoing approval covers future files and edits in subfolders. Stop before adding anything private. A save already closing can finish after stopping. Check the destination after an interrupted write.
- If a folder write fails after verification, sync stops. Use **Save file** to keep the verified copy before leaving the tab. The sender receives no delivery confirmation. Check for an empty file or existing copy before retrying.

Removing a source file does not delete a received copy. Automatic checks and **Sync now** use size and modification time. They can miss edits that preserve both. Choose **Check contents & sync** to read the entire folder and compare file contents for those edits. This can take time and drain the battery on large folders. Changed files transfer under the current approval.

Background tabs can delay scans. After the initial batch, a session accepts up to 20 GiB and 4,096 new versions. Browser storage and archive limits can stop it sooner.

## Updating

Stop active transfers first. Rebuild the page and server together from the same source revision. Restart the local server using the new files and reload both browser tabs. Start fresh invitations after restarting. See [build and test](BUILD.md) for the exact commands.
