---
title: Split Std.Tcp into TcpStream, TcpConnect and TcpListen
authors: [Nyanziba]
status: draft
issue:
touches: [lib.layers, api.std.process, api.std.tcp, target.wasm.output, target.wasm.external]
requires: []
related: [tcp, udp]
---

# Split Std.Tcp into TcpStream, TcpConnect and TcpListen

## Summary

Replaces the single effect `Tcp` with three effects in `Std.Tcp`:

- `TcpStream`: connection I/O shared by client and server connections (`read`, `write`, `upgrade_tls`, `close`)
- `TcpConnect`: client dialing (`connect`)
- `TcpListen`: server listening and accepting (`listen`, `accept`, `close`)

The system handlers are `SystemTcpStream`, `SystemTcpConnect` and `SystemTcpListen`. They require ProcessHost, stay in the `Process` layer, keep opaque `Connection` and add opaque `Listener`, and keep the existing guarantees of full-duplex `read` with `write`, defects for concurrent same-direction I/O or use outside `with`, timeouts through `Task.timeout`, and native waits through `em_on_readable` and `em_on_writable`. The effect `Tcp` is removed (a clean break). Server-side TLS is not added.

```emel
import Std.Bytes
import Std.Tcp.{
  TcpConnect, TcpStream, TcpListen,
  HostNotFound, ConnectionRefused, ConnectionClosed, AddressInUse, TcpFailure,
}

fn echo_once(host: String, port: Int) -> ()
  fails HostNotFound | AddressInUse | ConnectionClosed | TcpFailure
  uses { TcpListen, TcpStream } {
  listen <- TcpListen
  stream <- TcpStream
  listener = listen.listen(host, port)
  conn = listen.accept(listener)
  data = stream.read(conn, 512)
  data match {
    Some(bytes) -> stream.write(conn, bytes)
    None -> ()
  }
  stream.close(conn)
  listen.close(listener)
}

fn ping(host: String) -> Option[Bytes]
  fails HostNotFound | ConnectionRefused | ConnectionClosed | TcpFailure
  uses { TcpConnect, TcpStream } {
  dial <- TcpConnect
  stream <- TcpStream
  conn = dial.connect(host, 6379)
  stream.write(conn, Bytes.encode_utf8("PING\r\n"))
  reply = stream.read(conn, 512)
  stream.close(conn)
  reply
}
```

## Motivation

- The adopted proposal `tcp` left listening out on purpose: clients of PostgreSQL and Redis did not need it, and HTTP servers have `Http.serve`. Programs that speak raw TCP or WebSocket as a server need `listen` and `accept`.
- Connection I/O is the same after `connect` and after `accept`. Keeping `read`, `write`, `upgrade_tls` and `close` on one effect (`TcpStream`) lets client and server code share helpers such as `read_exact` without taking dialing or listening into their `uses`.
- Dialing and listening are separate capabilities. A client library should not require `TcpListen`; a server should not require `TcpConnect`. Three effects make those requirements precise.
- A single multi-effect system handler cannot implement both `TcpStream` and `TcpListen`: both declare an operation named `close`, and listing two effects with the same operation name is E4012 (`[effect.handler]`). Separate system handlers keep the name `close` on each effect.

## Proposal

### Syntax

No change to the language.

### Meaning

`Std.Tcp` keeps the types, errors and TLS settings of today, adds `Listener` and `AddressInUse`, and replaces `effect Tcp` with the three effects below. The system handlers replace `SystemTcp`.

```emel
# Std.Tcp
pub opaque type Connection
pub opaque type Listener

pub error HostNotFound(host: String)
pub error ConnectionRefused(host: String, port: Int)
pub error ConnectionClosed
pub error AddressInUse(host: String, port: Int)
pub error TlsFailure(message: String)
pub error TcpFailure(message: String)

pub enum Roots {
  SystemRoots
  Pem(text: String)
}

pub enum Verify {
  Full(roots: Roots)
  ChainOnly(roots: Roots)
  NoVerification
}

pub const VERIFY_FULL = Full(roots: SystemRoots)

pub effect TcpConnect {
  suspend fn connect(host: String, port: Int) -> Connection
    fails HostNotFound | ConnectionRefused | TcpFailure
}

pub effect TcpStream {
  suspend fn read(conn: Connection, max: Int) -> Option[Bytes]
    fails ConnectionClosed | TcpFailure
  suspend fn write(conn: Connection, data: Bytes) -> ()
    fails ConnectionClosed | TcpFailure
  suspend fn upgrade_tls(conn: Connection, server_name: String, verify: Verify) -> ()
    fails ConnectionClosed | TlsFailure | TcpFailure
  suspend fn close(conn: Connection) -> ()
}

pub effect TcpListen {
  suspend fn listen(host: String, port: Int) -> Listener
    fails HostNotFound | AddressInUse | TcpFailure
  suspend fn accept(listener: Listener) -> Connection
    fails TcpFailure
  suspend fn close(listener: Listener) -> ()
}

pub fn read_exact(conn: Connection, n: Int) -> Bytes
  fails ConnectionClosed | TcpFailure
  uses { TcpStream }

pub handler SystemTcpConnect: TcpConnect
pub handler SystemTcpStream: TcpStream
pub handler SystemTcpListen: TcpListen
```

- `connect`, `read`, `write`, `upgrade_tls`, `close` on a `Connection`, `read_exact`, the TLS rules (including refusing a handshake when unread bytes are held), full duplex, defects for concurrent same-direction I/O, and use of a `Connection` only inside the `with` of the handler that opened it, keep the meaning they have today under `Tcp`, with the effect names updated (`TcpConnect` / `TcpStream`) and defect messages naming those effects.
- `upgrade_tls` remains the client handshake on an open connection, as today. It applies to connections from `connect`. Server-side TLS on a connection from `accept` is not in this proposal.
- `listen` binds a listening socket to `host` and `port`. `host` is a name or an IP address written as a string. A `port` outside 1 to 65535 fails with TcpFailure. When the address is already in use, it fails with AddressInUse.
- `accept` waits until a peer connects and returns a `Connection`. That connection is used with `TcpStream`. Closing the listener does not close connections already returned by `accept`.
- `close` on a `Listener` closes the listener. Closing a closed listener does nothing. `accept` on a closed listener fails with TcpFailure.
- A `Listener` can be used only inside the `with` of the handler that opened it. Passing it to an operation, `close` included, after that `with` has ended, or to another handler than the one that opened it, is a defect.
- Several fibers MAY call `accept` on the same listener at once.
- There is no timeout. Write it with `Task.timeout`. When a fiber waiting in `connect`, `listen`, `accept`, `read`, `write` or `upgrade_tls` is interrupted, the wait is abandoned. The connection or listener stays open.
- `SystemTcpConnect`, `SystemTcpStream` and `SystemTcpListen` opened in the same `with` (including through `Process`) share one set of connections: a `Connection` from `connect` or from `accept` is used with `TcpStream` in that `with`. The release of `SystemTcpStream` closes every connection in that set that is still open. The release of `SystemTcpListen` closes every `Listener` it opened that is still open.
- Errors stay split by kind. Other host errors are TcpFailure.
- All three system handlers require ProcessHost and are bundled in `Process`, not `Platform`.
- On native, the handlers keep non-blocking sockets and wait with `em_on_readable` and `em_on_writable` (`[ext.c-host]`, `[target.native.event-loop]`), the portable readiness wait of the native C runtime.
- On JS: `node:net` (`createConnection`, `createServer`). On WASM: `wasi:sockets@0.3.0` (`tcp-socket` connect, listen, accept-tcp, and the streams of receive/send). `upgrade_tls` on native remains unavailable (E5001) until a later proposal.

### Typing rules

No new typing rules. Programs that used `{ Tcp }` now list `{ TcpConnect, TcpStream }` or the subset they need.

## Diagnostics

None. The defects keep messages and no codes. Calling `upgrade_tls` on native remains E5001 / E0412 as today.

## Compatibility

This is a clean break for the effect `Tcp`.

- The effect `Tcp` and the handler `SystemTcp` are removed. There is no compatibility alias and no `@deprecated` spelling of `Tcp`.
- A program that compiled against `Tcp` stops compiling until its `uses`, effect aliases and handler types name `TcpConnect` and/or `TcpStream` (and `TcpListen` when it listens).
- Migration for an existing client:

  ```emel
  # before
  uses { Tcp }
  tcp <- Tcp
  conn = tcp.connect(host, port)
  tcp.write(conn, data)
  reply = tcp.read(conn, 512)
  tcp.close(conn)

  # after
  uses { TcpConnect, TcpStream }
  dial <- TcpConnect
  stream <- TcpStream
  conn = dial.connect(host, port)
  stream.write(conn, data)
  reply = stream.read(conn, 512)
  stream.close(conn)
  ```

- `read_exact` moves from `uses { Tcp }` to `uses { TcpStream }`.
- `with Process` continues to provide the system TCP handlers; only the handler names inside the layer change (`SystemTcpConnect`, `SystemTcpStream`, `SystemTcpListen` in place of `SystemTcp`).
- Types and errors that stay (`Connection`, `HostNotFound`, `ConnectionRefused`, `ConnectionClosed`, `TlsFailure`, `TcpFailure`, `Roots`, `Verify`, `VERIFY_FULL`) keep their names. `Listener` and `AddressInUse` are added.
- The change lands in a minor release, as any breaking change to std (`docs/release.md` of emela-lang/emela).

## Implementation

- std: rewrite `std/tcp.emel`, `std/tcp.mjs` and `std/tcp.c` for the three effects and handlers; update `Process` in `std/process.emel`.
- Native: `listen` / `accept` on non-blocking sockets with `em_on_readable`; keep `getaddrinfo` on another thread for `connect` and for `listen` when `host` is a name.
- WASM: map `listen` and `accept` through `wasi:sockets` `tcp-socket`; import `wasi:sockets` when any of the three system handlers is reached.
- JS: `createServer` of `node:net` for `TcpListen`; existing client path for `TcpConnect` / `TcpStream`.
- Tests: keep the client echo tests; add a listen/accept echo on JS, native and WASM.
- Docs and examples that import `Tcp` are updated in the same implementation work.

## Alternatives

- Keep a single `Tcp` effect and add `listen` / `accept` to it. Rejected: every client would carry listening in its `uses`, and the original `tcp` proposal already separated listening as a later decision.
- One system handler `SystemTcp: TcpStream + TcpConnect + TcpListen`. Rejected: both `TcpStream` and `TcpListen` need `close`, which is E4012 on one handler.
- Rename one `close` (`close_listener`) so one handler can implement all three. Rejected: the operations are the same idea on different handles; separate handlers keep the name.
- Handler members for a listening socket (`Tcp.listen(...) { accept, close }`). Deferred: the three-effect split matches the approved shape and keeps `accept` as an ordinary suspend operation; aligning `Connection` with handler members remains the follow-up named in `handler-member`.
- A compatibility effect `Tcp` that forwards to `TcpConnect` and `TcpStream` for one minor version. Not chosen: Emela has no way to make one effect's operations the union of two effects without keeping a fourth effect and a fourth handler; a clean break is smaller. Revisit if Open questions ask for a deprecation window.
- Server-side TLS in this proposal. Rejected: it needs certificate and key material, a different handshake role, and would change `upgrade_tls` or add an operation; it is a separate proposal.
- Leave `SystemTcp` as a layer of the three handlers. Unnecessary: `Process` already bundles them.

## Prior art

- `node:net`: `Socket` for connection I/O, `createConnection` for dialing, `Server` / `createServer` for listening; connection I/O is shared after connect and after an accepted connection.
- `wasi:sockets@0.3.0`: `tcp-socket` separates `start-connect` / `finish-connect` from `start-listen` / `accept-tcp`, with the same streams for I/O on a connected socket.
- Go's `net`: `Conn` for I/O, `Dial` / `Listen` as separate entry points that return `Conn` or `Listener`.

## Open questions

- Should `listen` allow port `0` (an ephemeral port), and if so how does the program read the bound port back?
- Should a deprecation window keep a forwarding effect named `Tcp` for one minor release, or is the clean break enough given that `Std.Tcp` is new in 0.29?
- Ownership of connections from `accept`: is it enough that `SystemTcpStream` in the same `Process` with closes them on release, or must `accept` document a tighter rule?
- Is `upgrade_tls` on a connection from `accept` a defect, a TlsFailure, or left unspecified until server TLS exists?

## Decision
