# dtls

Shared DTLS roles, session states and SHA-256 certificate fingerprints.
No native dependency or capabilities. The optional [OpenSSL provider](openssl/)
owns the actual handshake, timers and record protection.

Exchange the fingerprint of the DER leaf certificate over an authenticated
signaling channel before starting DTLS. A fingerprint from an untrusted
offer only identifies the sender of that offer. Authenticate the signaling
peer and bind the offer and answer to the intended session. ICE consent
alone does not authenticate a file recipient.

For data channels the order is ICE selection, DTLS, SCTP, then DCEP.
Keep the UDP socket, peer addressing and scheduling in the caller.
See [RFC 8122](https://www.rfc-editor.org/rfc/rfc8122) and
[RFC 8261](https://www.rfc-editor.org/rfc/rfc8261).
