# Sources

Reached and checked on 2026-12-04. When a rule in the skill and a source disagree, re-read the source and report the disagreement.

| ID | Source | What it supports |
|---|---|---|
| SWE-BOOK | Winters, Manshreck, Wright (eds.), *Software Engineering at Google*, O'Reilly, 2020. Ch. 11 Testing Overview, ch. 12 Unit Testing, ch. 13 Test Doubles. https://abseil.io/resources/swe-book/html/ch11.html | Test through public APIs; test behaviors, not methods; a name that needs "and" is two tests; no logic in tests; which existing tests may change for a refactoring, a new feature, a bug fix, or a behavior change; prefer realism over isolation; prefer state testing to interaction testing; brittle and flaky tests cost productivity |
| TEST-SIZES | Stewart, "Test Sizes", Google Testing Blog, 2010. https://testing.googleblog.com/2010/12/test-sizes.html | Small tests use no network, database, file system, or sleep; medium tests stay on localhost |
| E2E | Wacker, "Just Say No to More End-to-End Tests", Google Testing Blog, 2015. https://testing.googleblog.com/2015/04/just-say-no-to-more-end-to-end-tests.html | Choose the smaller, more focused test that catches the same bug; keep end-to-end tests few |
| LONGER-TESTS | Dodds, "Write fewer, longer tests", 2019. https://kentcdodds.com/blog/write-fewer-longer-tests | One Arrange, as many Acts and Asserts as the workflow needs; "one assertion per test" is the pattern to avoid |
| XUNIT | Meszaros, *xUnit Test Patterns*, 2007. http://xunitpatterns.com/ | Assertion Roulette, Eager Test, Fragile Test, Erratic Test (Interacting Tests), Test Logic in Production |
| FLAKY | Luo, Hariri, Eloussi, Marinov, "An Empirical Analysis of Flaky Tests", FSE 2014. doi:10.1145/2635868.2635920 | Top root causes are async wait, concurrency, and test order dependency; most order dependencies are fixed by cleaning shared state; a rerun does not address the cause |
| MUTATION | Petrović, Ivanković, "State of Mutation Testing at Google", ICSE-SEIP 2018. https://research.google/pubs/state-of-mutation-testing-at-google/ | A test suite is checked by injecting a small fault and seeing whether a test fails; the spot-check and the "seen failing" completion item are the manual form |
| SMELLS | Bavota, Qusef, Oliveto, De Lucia, Binkley, "Are test smells really harmful? An empirical study", Empirical Software Engineering, 2015. https://link.springer.com/article/10.1007/s10664-014-9313-0 | Test smells are widespread and lower comprehension; grounds for deleting or merging low-signal tests |

## Known tension

LONGER-TESTS favors one long workflow test; SWE-BOOK and XUNIT warn against tests that verify several behaviors (Eager Test) and against indistinguishable assertions (Assertion Roulette). The skill resolves it this way: several Acts only when the sequence is the behavior, one behavior in the name, and every assertion identifiable on failure.

## Conventions (no source)

- Skipping tests for what the static type checker guarantees.
- The console guard, its allowlist classification, and the shared side-effect spy wiring.
- Reading the situation from the request wording. SWE-BOOK supplies only the change classification.
- The level table mixes size (resource limits) and scope, which Google treats as separate axes.
