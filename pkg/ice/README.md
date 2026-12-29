# ice

A single-component UDP ICE agent with a caller-driven clock. The pure
package handles check scheduling, short-term authentication, role
conflicts, triggered checks, nomination and consent. The optional
`ice.io` package handles host and randomness operations. See
[RFC 8445](https://www.rfc-editor.org/rfc/rfc8445) and
[RFC 7675](https://www.rfc-editor.org/rfc/rfc7675).

## Start with local addresses

1. Bind a UDP socket and retain it for the entire session. Generate fresh
   credentials and a tiebreaker. Exchange credentials and candidates over
   an authenticated signaling channel. Keep private addresses and credentials
   out of logs. Only share candidates with the intended peer.
2. For a wildcard IPv4 socket, `ice.io.hosts(fd)` returns local candidates
   using the actual bound port. For a specific interface or IPv6, use
   `Candidate.new` with its bound endpoint. A higher local preference
   wins within a type. Use the same preference for both ends only when
   appropriate. Avoid sending private candidates to an untrusted peer.
3. Create `Agent.new` and call `add` for compatible local/remote pairs.
   The checklist accepts up to 100 pairs. Start checking immediately.
   Add STUN mappings and TURN relays as they become available. A LAN-only
   session can skip external discovery entirely.
4. Poll at `deadline()` using monotonic milliseconds and fresh IDs from
   `ice.io.transaction_id()`. Send an outgoing check on its local path
   to the remote address. Give incoming Binding requests to `answer`
   and send its reply back on the same path. Give responses to `accept`.
   A local relay requires TURN wrapping and unwrapping. A remote relay
   address is the destination for the peer's packets.
5. Use only `selected(now)` for application traffic. `send_direct` takes
   the winning socket and an already protected buffer. The sender must
   continue servicing checks during the transfer. Stop immediately if
   consent expires. A new session needs new credentials and an agent.

Host pairs have the highest default priority. After a direct check starts,
ordinary relay checks wait two 50 ms pacing intervals. A new authenticated
request for an unvalidated pair interrupts ordinary backoff. The next
paced poll uses a fresh transaction. A delayed success from the earlier
transaction must still match that pair and arrive before its timeout.
Repeated copies of the same request do not restart the check. Once
nomination starts, the agent retries that nomination
before trying other pairs. Direct sends never enter the TURN serializer.
Shared Wi-Fi does not guarantee reachability when client isolation is on.

## Scope

This development profile uses regular nomination, symmetric source matching,
authenticated peer-reflexive discovery and a randomized 4–6 second consent
interval with a 30-second cutoff. It has one active route. The application
owns signaling, socket demultiplexing, TURN maintenance, ICE restarts,
credential rotation and DTLS. Full foundation freezing, mDNS, ICE-TCP,
multiple components and in-session renomination are outside this profile.
Do not use Blood's unaudited crypto in production.

From the prepared Blood workspace, run `blood test pkg/ice/ pkg/stun/`.
The community applications use direct routes only.
