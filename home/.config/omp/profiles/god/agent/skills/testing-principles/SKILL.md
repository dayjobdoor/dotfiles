---
name: testing-principles
description: Behavior-focused testing principles for writing, reviewing, or pruning tests in any language; examples use Vitest/Jest/Testing Library. Use when choosing unit/integration/smoke/E2E boundaries, consolidating over-split suites, auditing a whole suite (全テスト見直し, テスト削減・統合), or handling console and side-effect assertions. Not for the red-green TDD loop or test-runner API lookups.
---

# Testing Principles

Use **contract-first** tests: identify observable behavior, choose the smallest test level that proves it, then keep setup, actions, assertions, and side effects in one legible workflow.

## Situation

Decide one situation from the request wording and the repository state.

| Situation | Signals | First move | Edits |
|---|---|---|---|
| **New** | No test covers the behavior; "write tests", "add a test" | List the behaviors, then pick the smallest level that catches each (Test-level choice) | Add tests; leave existing tests unchanged |
| **Change** | Tests exist and must change: failing, flaky, slow, over-split; "fix", "reduce", "consolidate" | Classify the change (below) before touching a test | Yes |
| **Review** | "review", "audit", "what do you think"; no fix verb, or "don't change" | Suite audit steps 1–2, then report each finding with `path:line` and the rule it breaks | None |

A request that asks only for an opinion (no verb such as write, add, fix, reduce, consolidate) means Review. When wording and repository state disagree, the state wins (asked to "add tests" where tests already cover the behavior → Change).

Classify a Change first [SWE-BOOK ch. 12]:

- **Pure refactoring** → tests stay unchanged. Having to edit them means they are coupled to the implementation; fix that coupling.
- **New feature or bug fix** → add tests; existing tests stay unchanged.
- **Behavior change** → update the tests that pin the old behavior, but only when the request or the spec names the new behavior. If the code merely disagrees with a test, show both and ask which is right.
- **Over-split, slow, or duplicated suite** → Suite audit below.
- **Asked to add a test that already exists** → name the covering test with `path:line`; add only what is left uncovered.
- **Flaky test** → find the root cause (async wait, concurrency, order dependency) and fix it with a condition wait or state cleanup. A rerun, skip, or longer timeout is a workaround, not a fix [FLAKY].

## Workflow model

Model each test on a **manual tester's workflow**, not on assertion count.

- One user-facing workflow or state transition → one top-level `test(...)`.
- **Single Arrange** per test; multiple Acts and Asserts are fine when the sequence itself is the behavior under test [LONGER-TESTS]. The test name still states one behavior without "and" [SWE-BOOK ch. 12].
- Keep intermediate-state assertions inside the workflow that produces them rather than splitting one assertion per test. Make each assertion identifiable when it fails: a distinct matcher or a message, never a row of look-alike asserts [XUNIT].
- Re-render the same component for prop updates inside one test; do not mount it twice in the same test for separate concerns.

## Test-level choice

Choose the smallest level whose failure class covers the risk under test [TEST-SIZES]:

| Test level | Failures only this level catches |
|---|---|
| Unit | Wrong results from pure logic or isolated handlers |
| Integration/server | Miswired interaction across real local boundaries — persistence, middleware, handlers |
| Smoke / contract | Transport, auth, or session failures invisible in-process |
| E2E | Browser-only failures: rendering, navigation, real input |

Keep E2E to a few important happy paths [E2E]. Add a slower test only when its boundary catches a failure the smaller test cannot observe.

## Test design

- Name intent plainly, including expected behavior: `auth handler returns 400 for invalid JSON`.
- Split independent contracts into separate tests; combine assertions when they depend on the same rendered object, request, response, or state transition.
- Inline setup per test so tests share no mutable state; build factories that return ready-to-run objects; use `using`/`Symbol.dispose` only when cleanup is real.
- Start from observable contract; keep tests offline with local fakes and fixtures, not public internet or third-party services.
- Assert structured output, user-visible outcomes, or stable public contracts; incidental prose (tool descriptions, usage hints, warnings, configuration strings) is an unstable contract.
- Keep test bodies free of logic (loops, conditionals, built-up strings) and write expected values as literals [SWE-BOOK ch. 12].
- Test runtime behavior; leave what the static type checker already guarantees to the type check.
- Add regression tests when failure is plausible and the flow justifies maintenance cost — not bug histories whose contract value has lapsed.
- Delete or merge **low-signal tests**: tiny wrappers, magic-number asserts, impossible edge cases, and suites that only duplicate what a shorter workflow test already proves. More green checks ≠ more confidence; smell-laden tests are harder to understand [SMELLS].

## Console output and side effects

Read [references/console-and-sinks.md](references/console-and-sinks.md) when a test fails on an unexpected `console.error` / `console.warn`, when logging is part of the contract, or when global setup mocks a sink (audit log, metrics, analytics). Never silence console output just to make a test pass: an unexpected warning is often the regression.

## Suite audit

Use when asked to review all tests, reduce the test count, or raise suite quality. Goal: **fewer, higher-signal tests that are easier to maintain** — never fewer contracts covered.

1. **Inventory**: list test files by level, count tests, note runtime and flaky or order-dependent ones.
2. **Classify** each test: keep, merge, rewrite, or delete. Smells: hand-invented (not real-shaped) test data, mocks of your own modules or mock-only assertions, tests mirroring the implementation or test-only code in prod, the same contract proven at several levels, stale bug histories and removed features, shared mutable state / sleeps / real clock or network.
3. **Apply** (Change only) in that order. Merge before delete; delete only what no remaining test needs.
4. **Spot-check** (Change only): for 2–3 merged or deleted contracts, break the behavior briefly and confirm a remaining test fails [MUTATION]. Revert the break.
5. **Report**: counts before/after, what merged or was deleted and why, remaining gaps. In Review, report the classification with `path:line` evidence and stop.

## Running tests

Use the project's documented test command for the boundary you changed. Prefer targeted file or project paths when diagnosing failures — broad patterns often pull in slow smoke or E2E suites unrelated to the change.

## Completion check

Before finishing a test change, verify:

1. Each test's level is justified by the boundary it observes.
2. Console and side-effect assertions are made or explicitly allowlisted.
3. The appropriate project test command ran for the changed boundary; if unavailable, document a targeted substitute.
4. Each new or rewritten test was seen failing with its behavior broken or absent. After a suite audit, the spot-check stands in for merged tests.

## Grounds

Bracketed IDs point to [references/sources.md](references/sources.md). Read it when asked why a rule holds or when a rule seems not to fit. Rules listed there as convention have no source.
