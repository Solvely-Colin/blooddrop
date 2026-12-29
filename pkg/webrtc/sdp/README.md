# webrtc.sdp

A bounded, pure Blood SDP profile for a single UDP WebRTC data channel
media section, with no dependency on OpenSSL or socket I/O.

* Use `Description.text()` for an offer with `.ActPass`, the local
  certificate fingerprint, fresh ICE credentials and a session ID.
  Send the result on authenticated signaling. SDP contains ICE secrets.
* Parse incoming descriptions with `webrtc.sdp.parse`. Match the MID and
  answer with `.Active` or `.Passive`. `local.role(remote)` validates
  this pairing and returns the local DTLS role. It is independent of
  the ICE controlling role. A new negotiation requires distinct identities.
* Pass only the verified peer description's fingerprint to DTLS. Map
  `remote.port` to the SCTP destination and `local.port` to its source.
  These SCTP ports are independent of ICE's UDP ports.
* `remote.send_limit(local_cap)` bounds the entire user message. A missing
  max-message-size defaults to 65536. Zero allows any size within the
  local cap. The DTLS record limit bounds individual SCTP packets instead.
* For trickle ICE, parse UDP candidate values with `Candidate.parse`.
  `endpoint(.None)` handles numeric IPv4 and IPv6. Hostnames ending in
  `.local` require a separate, explicit local mDNS resolution and
  `endpoint(.Some(ip))`. Parsing never triggers DNS or network traffic.

The parser limits input to 64 KiB, 512 lines, 2048 bytes per line and 100
candidates. It rejects ambiguous role, credential, fingerprint and transport
fields. It accepts session- or media-level credentials and SHA-256 pins
once per description. This is a narrow profile for new data sessions.
It does not support audio/video sections, multiple media lines,
ICE-TCP, legacy sctpmap, arbitrary DNS names or ICE-lite.

See [RFC 8841](https://www.rfc-editor.org/rfc/rfc8841) and
[RFC 8839](https://www.rfc-editor.org/rfc/rfc8839).
