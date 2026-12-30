# Console output and side-effect sinks

## Console output

When the project guards console output in global test setup, unexpected `console.error` and `console.warn` should fail tests unless explicitly handled. Keep allowlists narrow so unrelated regressions stay visible. If the project has no guard, assert the console output your test expects and leave global setup unchanged unless asked to add a guard.

When logging is part of the contract, assert it with the project's exported spies:

```ts
test('retries on 429', () => {
  consoleWarn.mockImplementation(() => {}); // console spy exported by the project's test setup
  retry(request);
  expect(consoleWarn).toHaveBeenCalledWith('http.retry', expect.any(Error));
});
```

Prefer stable first-argument tags plus `expect.any(Error)`; assert call count when deterministic.

When the guard fails a test, classify the failing tag before silencing it:

| Failing output is | Action |
|---|---|
| Contract logging | Assert with the project's `consoleError`/`consoleWarn` spies as above |
| Expected incidental noise | Use the project's allowlist helper with exact expected message tags |
| Known runtime/tooling noise | Use the project's scoped runtime-noise silencer, if one exists |
| None of these | Investigate — an unexpected warning is often the regression the guard exists to surface |

## Side-effect sinks

When global test setup mocks a side-effect sink (audit log, metrics, analytics), import the shared spy and assert expected events, including `not.toHaveBeenCalled()` when no event is expected. Assert the spy only when the side effect itself is the contract; otherwise assert the resulting state [SWE-BOOK ch. 13].

When testing the real pipeline, opt out with `vi.unmock()` (Vitest) or `jest.unmock()` (Jest) on the **same module id the setup file registered** — read the setup file or spy module comment for the exact path/alias.

When overriding other exports from that module, declare a local `vi.mock(...)` / `jest.mock(...)` and route the sink function back through the shared spy so per-test assertions stay consistent.
