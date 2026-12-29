# dtls.openssl

Experimental fingerprint-authenticated DTLS 1.2 for WebRTC data channels.
The optional C adapter uses OpenSSL 3.5 datagram memory BIOs. It does not
send packets or own sockets. OpenSSL runs in the host process with native
privileges, system entropy and wall-clock access. Its clock and random
generator are independent of mocked Blood services.

When built with SRTP support the server can answer a WebRTC peer's
`use_srtp` extension with an AES-GCM profile, including on data-only
connections. This is handshake negotiation only. The adapter exports
no media keys and implements no audio or video transport.

## Build

The shim sets `OPENSSL_NO_FILENAMES` for this translation unit. OpenSSL
allocation diagnostics omit the local file name and line. This keeps the
absolute checkout path out of the resulting application. To check a release,
build it in two different directories with the same toolchain, target,
CPU setting and SDK, then compare the executables byte for byte.

Use a maintained OpenSSL 3.5 development installation with matching runtime
libraries. Linux and macOS link `ssl` and `crypto` from the compiler's
standard search paths. On Windows x64 stage the OpenSSL SDK under this
package's ignored `target/openssl` directory. For a trusted SDK with
`include`, `lib` and `bin` directories, from the repository root in PowerShell:

```powershell
$dest = 'pkg/dtls/openssl/target/openssl'
New-Item -ItemType Directory -Force "$dest/include","$dest/lib" | Out-Null
Copy-Item "$sdk/include/openssl" "$dest/include" -Recurse -Force
Copy-Item "$sdk/lib/libssl.lib","$sdk/lib/libcrypto.lib" "$dest/lib" -Force
$env:Path = "$sdk/bin;$env:Path"
blood test --engine native pkg/dtls/
```

The caller opts in with
`Dep { name: "dtls.openssl", caps: [.Random, .Clock], allow_ffi: true }`
and `provide { dtls.openssl.Sys }`. The SDK, import libraries, DLLs and
private keys must stay out of the source tree's tracked files.

## Drive one connection

1. Create `Session.new(mtu)` with a UDP payload budget of 1200–16384
   bytes. Immediately arrange `defer dtls.openssl.Session.close(move session)`.
   Each linear session owns one new P-256 key and a one-day self-signed
   certificate. Share only `fingerprint()` through authenticated signaling.
2. After ICE selects a path, call `start(role, remote_fingerprint)` once.
   Route only DTLS packets from the chosen peer to this session. Do not
   allocate sessions for arbitrary unsolicited UDP packets.
3. Drain `poll()` until `.None`, sending each borrowed output separately.
   Schedule `tick()` after the relative delay from `timeout_ms()`. Recheck
   the delay after I/O. Apply an overall caller-owned handshake deadline,
   including the wait for the first packet. Timers use OpenSSL's clock.
4. Pass a whole datagram to `receive`. Once connected, drain `read()`
   until `.None`, then drain `poll()` again. Consume each borrowed slice
   before mutating the session. On `DrainFirst`, drain prior work and
   retry the same input. On `Protocol` discard the session.
5. Only `.Connected` permits application writes. Use `payload_limit()`
   as the SCTP packet ceiling, rounding down to a multiple of four.
   This is smaller than the UDP budget. Feed one packet to `send` at a
   time and drain output. Recalculate transport overhead on path changes.
6. After SCTP shutdown, call `shutdown()`, drain the alert, feed peer
   alerts and repeat shutdown until closed or the application deadline.
   Release the session on every exit.

## Trust model and scope

Both sides must present the exact signaled SHA-256 leaf pin. The callback
allows the untrusted self-signed leaf only with that matching pin and a
valid time interval. This profile is separate from public Web PKI and DNS
hostname verification. It requires Extended Master Secret, ephemeral
ECDHE and ECDSA with AES-GCM or ChaCha20-Poly1305. Compression, tickets,
renegotiation and session caching are disabled. No plaintext or key logging
callbacks are installed. The native provider performs record authentication,
replay filtering and handshake retransmission.

The implementation does not provide signaling authentication, DTLS-SRTP,
audio/video, DTLS 1.3 or cross-session resumption. Its integration and
native adapter have not been independently security-audited.
