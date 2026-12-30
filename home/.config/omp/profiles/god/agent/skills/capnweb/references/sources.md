# Sources

Reached and checked on 2026-12-04 against capnweb 0.13.1. The project is young: when the installed version and a rule disagree, the installed types and the official docs win, and the report says so.

| ID | Source | What it supports |
| --- | --- | --- |
| CW-SECURITY | Cap'n Web docs, "Security Considerations". https://capnweb.com/guides/security/ | Authenticate in-band, never by cookie. Pipelining is cheap for an attacker, so rate-limit in the application; a load balancer does not help. Nested `.map()` is N×M calls. Unawaited calls stay in the export table with no cap. `limits` covers message size, nesting depth, and bigint digits only. Types are not validation. `Object.prototype` members are unreachable and `toJSON` is stripped. TypeScript `private` is not private. Stubs captured by `.map()` go to the peer |
| CW-VALIDATION | Cap'n Web docs, "Runtime Validation". https://capnweb.com/guides/validation/ | `@validateRpc()` needs the bundler plugin or CLI transform and fails closed; Zod, ArkType, typia, and ts-runtime-checks also work |
| CW-CONCEPTS | Cap'n Web docs, core concepts (values, RpcTarget, map, disposal, promises). https://capnweb.com/concepts/disposal/ | The caller disposes every stub. A stub passed as an argument is disposed when the call completes, so `dup()` to keep it. HTTP batch normally needs no disposal. Dispose an unused `RpcPromise`. `.map()` must be synchronous and side-effect free. `RpcTarget` does not expose instance properties. An `RpcPromise` built from a `Promise` has an unbounded queue |
| CW-TRANSPORTS | Cap'n Web docs, HTTP batch, WebSocket, sessions and reconnection. https://capnweb.com/transports/http-batch/ | Stubs are dead after a batch completes. No automatic reconnect; a broken stub stays broken. Make mutations idempotent or tag them with a client ID |
| CW-PROTOCOL | Cap'n Web docs, "Wire Protocol". https://capnweb.com/reference/protocol/ | Message kinds; IDs are never reused; HTTP batch is newline-delimited |
| CW-REPO | cloudflare/capnweb, README and CHANGELOG. https://github.com/cloudflare/capnweb | The documentation site is the source of truth. `Map`/`Set` since 0.13.0, `new RpcPromise(promise)` since 0.12.0, `limits` since 0.10.0 |
| CAPNP-RPC | Cap'n Proto, "RPC Protocol". https://capnproto.org/rpc.html | Promise pipelining folds a chain of dependent calls into one round trip; capabilities are first-class |
| ROBUST-COMPOSITION | Miller, *Robust Composition: Towards a Unified Approach to Access Control and Concurrency Control*, PhD thesis, Johns Hopkins University, 2006. http://www.erights.org/talks/thesis/ | Principle of least authority; a broken reference stays broken; promise pipelining reduces the cost of latency |
| RFC6455 | Fette, Melnikov, *RFC 6455: The WebSocket Protocol*, §10.2, 2011. https://www.rfc-editor.org/rfc/rfc6455.txt | A server meant for specific sites should verify `Origin` and reject others |

## Conventions (no source)

- The doctor runbook. There is no official diagnostic procedure or `doctor` command.
- "SSE is not a Cap'n Web transport" is inferred from its absence in the official transport list.
- Requiring a passing integration test over the real transport before calling work done.
- Reading the situation from the request wording and the dependency state.

## Not verified

The `@hono/capnweb` README beyond its Node example, and concrete Workers CPU limits.
