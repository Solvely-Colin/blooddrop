# stun

A pure Blood UDP codec and Binding transaction. No sockets, DNS, clock,
random generator or background jobs. See [RFC 8489](https://www.rfc-editor.org/rfc/rfc8489)
and the [RFC 5769 test vectors](https://www.rfc-editor.org/rfc/rfc5769).

* Create `Transaction.binding(server, id, now, deadline)` with a fresh
  unpredictable 96-bit ID. Use monotonic milliseconds. Call `poll(now)`
  immediately and again at `deadline()`. Transmit each returned slice to
  the same server using the socket intended for peer traffic.
* Pass received source addresses and complete datagrams to `mapped`.
  Ignore unrelated packets. Retire the transaction on success or expiry.
  A reflexive address describes a mapping observed by this server. A
  separate ICE connectivity check establishes reachability from a peer.
* For other methods use `Writer.start`, the attribute writers and
  `finish(key, fingerprint)`. The next write invalidates the borrowed
  output. An empty key omits integrity. `decode` bounds the attributes and
  checks a fingerprint if present. Call `Packet.verify` before trusting
  authenticated attributes. Reuse its scratch buffer.

This early profile supports IPv4 and IPv6 XOR addresses, HMAC-SHA1
MESSAGE-INTEGRITY and CRC32 FINGERPRINT. It rejects SHA-256 integrity
and does not implement the entire STUN extension registry. The caller
owns method-specific checks. Blood's crypto is unaudited.
