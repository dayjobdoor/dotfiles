---
name: capnweb
description: Cap'n Web (capnweb) object-capability RPC for JavaScript runtimes. Use when designing RpcTarget/RpcStub APIs, choosing HTTP batch, WebSocket, MessagePort or custom transports on Workers, Node, Deno, Bun or Hono, using promise pipelining and .map(), managing stub disposal, running SSE beside RPC, interoperating with Workers RPC, or securing, testing, diagnosing or reviewing Cap'n Web code.
---

# Cap'n Web

Use Cap'n Web as an object-capability RPC layer for JavaScript runtimes. The official docs under `packages/docs` in the repository (published at capnweb.com) are the source of truth, ahead of the README. Prefer current package types over remembered API details; the project is young and its API evolves.

## Situation

Decide one situation from the request wording and the repository state.

| Situation | Signals | First move | Edits | Read |
| --- | --- | --- | --- | --- |
| **New integration** | `capnweb` is not a dependency yet; "add", "design an API" | Choose HTTP batch or WebSocket from the trade-offs (batch is cheap and needs no disposal, but the server cannot call back), then design the API to hand out authenticated capabilities [CW-TRANSPORTS, CW-SECURITY] | Yes: add the dependency, then Workflow steps 1–7 | core-api.md, then the transport's reference |
| **Fix or diagnose** | The dependency exists and there is a symptom: failure, hang, too many requests, type error | Check the installed version against the CHANGELOG [CW-REPO], then follow the symptom's runbook | Once the cause is shown, and only if a fix was asked for | doctor.md |
| **Review** | "review", "audit", "check before merge"; "don't change" | Walk the review order as a checklist and report findings by priority with `path:line` evidence | None | review.md and anti-patterns.md |

A symptom without a fix verb is still diagnosis, with no edits: follow doctor.md and report the cause. A usage question is none of the three: read the routed reference and answer. Only a request to review or check, with no symptom, is Review. When wording and repository state disagree, the state wins ("add capnweb" where it is already wired → extend it from Workflow step 2, not a second integration).

## Workflow

1. **Inspect Cap'n Web wiring first.** Read the installed `capnweb` declarations (`dist/*.d.ts`), the active export condition (`workerd`, `bun`, or default), and the server adapter in use (`@hono/capnweb`, Workers, Node `ws`, Bun, Deno, or custom `RpcTransport`). Confirm version-specific signatures before changing calls or transports.
2. **Choose the topology.** Decide whether the connection is one-shot HTTP batch, long-lived WebSocket, `MessagePort`, or a custom bidirectional transport. Decide which side exports the main `RpcTarget`; sessions are symmetric even when the application calls one side “server”.
3. **Define the capability surface.** Put the public TypeScript interface in a shared module when client and server share source. Implement exported classes with `extends RpcTarget`; expose only intended prototype methods and use JavaScript `#private` members for methods that must not be remotely callable.
4. **Model latency explicitly.** Use `RpcPromise` for dependent calls [CAPNP-RPC] and `Promise.all` for batch results. Use `.map()` only for synchronous, RPC-only recordable callbacks. Do not pull intermediate values locally when a pipeline can express the dependency.
5. **Model ownership.** Dispose long-lived stubs, promises, returned objects, and retained callbacks. Use `using` when supported or call `[Symbol.dispose]()` explicitly. Duplicate a stub with `.dup()` before retaining it beyond the call that supplied it.
6. **Secure the boundary.** Treat TypeScript as compile-time only. Authenticate in-band when browser WebSockets prevent reliable custom headers, validate `Origin` when the endpoint is not intentionally cross-origin, validate all untrusted values at runtime, and apply operation, CPU, message-size, and transport payload limits.
7. **Verify behavior.** Run an integration test over the selected transport and assert request counts for batching/pipelining, disposal of retained references, reconnect/error behavior, authorization, malformed inputs, and large payload handling. Done when that test passes against the real transport and covers every listed assertion that applies to the change.

## Route to references

Load a reference only when its route matches the task. For API design or integration work, start with [references/core-api.md](references/core-api.md) and read the entire file.

- **Transports and runtimes (Workers, Node, Deno, Bun, Hono, MessagePort, custom):** [references/transports.md](references/transports.md).
- **WebSocket lifecycle, SSE/EventSource coexistence, reconnect, and Hono real-time routes:** [references/realtime.md](references/realtime.md).
- **Security, authentication, validation, limits, and threat review:** [references/security.md](references/security.md).
- **Custom transport implementation or wire debugging:** [references/protocol.md](references/protocol.md).
- **A failure or hang:** [references/doctor.md](references/doctor.md).
- **Review or best-practice audit:** [references/anti-patterns.md](references/anti-patterns.md) + [references/review.md](references/review.md).
- **TypeScript contracts, export conditions, and upgrade/type failures:** [references/type-system.md](references/type-system.md).
- **Test strategy, fixtures, and release checks:** [references/testing.md](references/testing.md).

## Design rules

- Treat every remote call as fallible and latency-sensitive; do not hide network calls behind APIs that look purely local without documenting that contract.
- Keep the RPC interface capability-oriented: return the smallest `RpcTarget` or callback capability needed for the next operation rather than a broad ambient service [ROBUST-COMPOSITION].
- Keep serialization boundaries explicit. Pass data by value when a snapshot is intended; pass an `RpcTarget` or function only when the recipient should retain a callable capability.
- Do not assume arbitrary application classes or cycles serialize. `Map`/`Set` need capnweb ≥0.13 and cannot hold promises or `Blob`s as direct elements or keys. Check the installed version and the core reference before choosing a value shape.
- Do not send secrets through logs, error stacks, serialized payloads, or debug traces. Redact RPC arguments and returned errors in observability code.
- Prefer the built-in transport helpers and runtime adapters before implementing `RpcTransport`; custom transports are a protocol and flow-control responsibility, not merely a `send()` wrapper.

## Grounds

Bracketed IDs point to [references/sources.md](references/sources.md). Read it when asked why a rule holds or when the installed version behaves differently. In a finding, cite the evidence (`path:line`) and the source ID; say "convention" when a rule has none.
