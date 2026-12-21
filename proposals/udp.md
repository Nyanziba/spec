---
title: Minimal unicast Std.Udp
authors: [Nyanziba]
status: draft
issue:
touches: [lib.layers, api.std.process, api.std.udp (new), target.wasm.output, target.wasm.external]
requires: []
related: [tcp, tcp-stream-connect-listen]
---

# Minimal unicast Std.Udp

## Summary

Adds `Std.Udp` to the platform layer: a minimal unicast UDP API as the effect `Udp` with `bind`, `recv_from`, `send_to` and `close`, an opaque `Socket` handle, structured errors in the style of `Std.Tcp`, and the system handler `SystemUdp` in the `Process` layer (ProcessHost). Multicast and broadcast are non-goals and wait for a later proposal.

```emel
import Std.Bytes
import Std.Udp.{Udp, HostNotFound, AddressInUse, UdpFailure}

fn poke(host: String, port: Int) -> Bytes
  fails HostNotFound | AddressInUse | UdpFailure
  uses { Udp } {
  udp <- Udp
  sock = udp.bind("0.0.0.0", 0)
  udp.send_to(sock, Bytes.encode_utf8("ping"), host, port)
  (data, _, _) = udp.recv_from(sock, 512)
  udp.close(sock)
  data
}
```

## Motivation

- The proposal `tcp` said that when UDP is needed, `Std.Udp` is proposed separately as an effect at the same level as `Std.Tcp`, not as a lower-level `Std.Sockets`.
- Unicast datagrams are enough for DNS stubs, simple discovery, QUIC experiments and game or media prototypes that do not need multicast groups or broadcast.
- Multicast and broadcast need extra options (group membership, interface selection, permission to broadcast). Putting them in the first `Std.Udp` would block a small, portable unicast surface. They are deferred.

## Proposal

### Syntax

No change to the language.

### Meaning

```emel
# Std.Udp
pub opaque type Socket

pub error HostNotFound(host: String)
pub error AddressInUse(host: String, port: Int)
pub error UdpFailure(message: String)

pub effect Udp {
  suspend fn bind(host: String, port: Int) -> Socket
    fails HostNotFound | AddressInUse | UdpFailure
  suspend fn recv_from(sock: Socket, max: Int) -> (Bytes, String, Int)
    fails UdpFailure
  suspend fn send_to(sock: Socket, data: Bytes, host: String, port: Int) -> ()
    fails HostNotFound | UdpFailure
  suspend fn close(sock: Socket) -> ()
}

pub handler SystemUdp: Udp
```

- `bind` creates a UDP socket and binds it to `host` and `port`. `host` is a name or an IP address written as a string. A `port` outside 0 to 65535 fails with UdpFailure. Port `0` asks the host for an ephemeral port. When the address is already in use, it fails with AddressInUse.
- `recv_from` returns at least 1 and at most `max` bytes of one datagram, the peer's address as a string, and the peer's port. A `max` less than 1 is a defect. It waits until a datagram arrives. Truncation when the datagram is longer than `max` is reported as UdpFailure (the datagram is not returned in part without a signal).
- `send_to` sends all of `data` as one datagram to `host` and `port`. An empty `data` is allowed. A `port` outside 1 to 65535 fails with UdpFailure. `host` is resolved when it is a name; failure to resolve is HostNotFound.
- `close` closes the socket. Closing a closed socket does nothing. `recv_from` and `send_to` on a closed socket fail with UdpFailure.
- There is no timeout. Write it with `Task.timeout`. When a fiber waiting in `bind`, `recv_from` or `send_to` is interrupted, the wait is abandoned. The socket stays open.
- The release of `SystemUdp` closes every socket it opened that is still open. A socket can be used only inside the `with` of the handler that opened it. Passing a socket to an operation, `close` included, after that `with` has ended, or to another handler than the one that opened it, is a defect.
- Two concurrent `recv_from`s on the same socket, or two concurrent `send_to`s, are a defect. A `recv_from` and a `send_to` on the same socket MAY run concurrently.
- Errors are split by kind, as in `Std.Tcp` and `FileSystem`. Other host errors are UdpFailure, with the reason in `message`.
- `SystemUdp` requires ProcessHost and is bundled in `Process`, not `Platform`.
- Multicast (joining groups, multicast destinations) and broadcast (sending or receiving broadcast datagrams, SO_BROADCAST) are not provided. Attempts that the host rejects for that reason are UdpFailure. A later proposal may add them.
- Targets: `node:dgram` on JS; POSIX `socket`/`bind`/`recvfrom`/`sendto` with `em_on_readable` and `em_on_writable` on native; `wasi:sockets@0.3.0` `udp-socket` on WASM. `emela run` already passes network flags when `wasi:sockets` is imported (`[target.wasm.run]`).

### Typing rules

No new typing rules.

## Diagnostics

None. The defects have messages and no codes.

## Compatibility

- Only `Std.Udp` and `SystemUdp` in `Process` are added. No existing program changes meaning.
- Names live under `Std.Udp`, so they do not collide with a user's names unless imported. `HostNotFound` and `AddressInUse` in `Std.Udp` are distinct types from those in `Std.Tcp`.

## Implementation

- std: `std/udp.emel`, `std/udp.mjs`, `std/udp.c`; add `SystemUdp` to `Process`.
- Native: non-blocking datagram sockets; `getaddrinfo` on another thread when `host` is a name.
- WASM: `udp-socket` of `wasi:sockets/types@0.3.0`; import `wasi:sockets` when `SystemUdp` is reached (shared with TCP when both are reached).
- Tests: local unicast echo on JS, native and WASM.

## Alternatives

- Put UDP under `Std.Tcp` or a shared `Std.Net`. Rejected: the modules are named after what they provide (`tcp` Alternatives); UDP is its own effect at the same level.
- Expose `Std.Sockets` at the `wasi:sockets` level and write UDP in Emela. Rejected for the same reasons as in `tcp`: JS and native would still need a platform boundary at this level.
- Include multicast and broadcast now. Rejected: the approved scope is minimal unicast; group membership and broadcast permissions are a separate proposal.
- Connected UDP (`connect` on a datagram socket, then `send`/`recv` without addresses). Deferred: unicast with explicit peers covers the first uses; connected mode can be a later addition.
- Return `Option[Bytes]` or a record type from `recv_from` instead of `(Bytes, String, Int)`. The triple matches the peer address and payload in one return without a new value type; a `Datagram` type can be added later if helpers grow.

## Prior art

- `node:dgram`: `bind`, `send`, `message` events with address and port; multicast APIs are separate (`addMembership`).
- `wasi:sockets@0.3.0`: `udp-socket` with `start-bind`, `receive`, `send`, distinct from `tcp-socket`.
- POSIX: `recvfrom` / `sendto` as the unicast core; multicast and broadcast are socket options and special addresses.

## Open questions

- Should port `0` on `bind` expose a way to read the chosen local port and address (for example `local_addr`), or is that left to a later proposal?
- On truncation of a datagram larger than `max`, is UdpFailure the right signal, or should `recv_from` return the truncated bytes together with a flag?
- Should `HostNotFound` and `AddressInUse` be shared value types across `Std.Tcp` and `Std.Udp`, or is duplication per module (as proposed) enough?

## Decision
