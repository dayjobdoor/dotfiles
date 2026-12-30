---
name: manage-docs
description: >-
  Project documentation without fabricated facts. Bootstrap a minimal docs/ plus AGENTS.md from
  code, CI and manifests; Sync README and docs quotes to runtime facts after a change or release
  (docs drift, stale README); Add-topic for one file such as DESIGN.md, REVIEW.md, pattern or
  maintenance; Reorganize existing docs on request (merge, dedup, rename, move, split); Review
  docs against code read-only and report the drift.
  Not for tutorials, changelogs, prose-only rewrites, or README copywriting.
---

# manage-docs

Every written claim needs an owner and a source read this session. No source → leave it out. A wrong or empty file becomes the next session's truth.

## Terms

- **Runtime fact**: what code, CI, or a manifest decides (commands, defaults, dependencies, public surface). Docs quote it.
- **Intent**: what `docs/`, `DESIGN.md`, and `ROADMAP.md` decide (what ships, duties, appearance).
- **Drift**: a doc quotes a runtime fact wrongly → patch the quote.
- **Conflict**: a requirement or other intent disagrees with what the code does, and it is not a mere quote → change neither; show both lines and ask which is right.
- **Gap**: two runtime sources disagree on one fact (two CIs, two schemas) → write neither; report both.
- **Unknown**: no owner or no source → do not write; report it.

Source ranking: commands come from **CI > manifest scripts > comments**; defaults from **code / schema > README**; dependencies from **lockfile / manifest > docs**. An external URL is a pointer, never a source.

## Where things live

| Place | Holds |
|---|---|
| `README`, `CONTRIBUTING` | The human door: install, commands, flags, samples, all runtime quotes. No intent |
| `docs/`, `DESIGN.md`, `ROADMAP.md` | Intent |
| `AGENTS.md` | Short bans, reading order, build and test command quotes [AGENTS-MD] |
| `REVIEW.md` | Guidance for a review agent; links to `docs/` |

This layout is a default. If the repository already uses another one, keep it, and keep its filenames.

Asked *why* the docs are split this way → read [`references/background.md`](references/background.md).

## Pick one route

First match wins. Run only that route: mixing create and sync leaves both wrong.

| # | Signal | Route |
|---|---|---|
| 1 | "review", "audit", "check only", "don't change"; no write asked for | **Review** |
| 2 | Prose polish, or a reshuffle nobody asked for | **Stop**: say why and change nothing |
| 3 | Fix a command, flag, dependency, or install step in an existing README / CONTRIBUTING / docs file | **Sync**, that file |
| 4 | Merge, dedup, rename, move, or split existing docs | **Reorganize** |
| 5 | Create one named file that does not exist yet, or cover one new topic with a reason (UI → `DESIGN.md`, quality gate → `pattern.md`, threats → `security.md`), whether or not `docs/` exists | **Add-topic** |
| 6 | Initialize or set up the docs | **Bootstrap** |
| 7 | "This change / PR / session shipped" | **Sync**, facts the change touched [DOCS-AS-CODE] |
| 8 | "Docs feel stale", a release, everything | **Sync**, every fact |

Cannot tell create from sync → ask one question. If nobody can answer, stop and report what is missing instead of guessing a layout.

## Bootstrap

Read [`references/catalog.md`](references/catalog.md) in full before creating, naming, or moving any file. It names the three default files, the conditions that add more, and what each file must not contain.

1. Read every manifest present, the CI, and any README / AGENTS. In a monorepo, separate root from package.
2. Ask only what those cannot answer, 2–3 questions at a time: owners, and what ships or does not.
3. Write the default files. Add another only when its condition in the catalog holds. A file without an owner and a source is not created; list it as an Unknown [DIATAXIS, C4].

## Sync

Read the runtime source, then patch only the mismatches. No mismatch → say "no drift" and stop. Never create `docs/` here.

| Runtime source | Compare | Quoted in |
|---|---|---|
| Manifest, lockfile | scripts, dependencies, entry points, published artifacts | README, CONTRIBUTING |
| CI | test, lint, and build commands | README, CONTRIBUTING, AGENTS.md |
| Code, schema | defaults, flags, public surface | README samples, `docs/` that restate them |
| Config template | values people copy | README samples |
| Source layout | module roles and names | README map, `architecture.md`, `directory.md` |

- Monorepo: compare a package's docs with that package, the root's with the root. Do not copy root scripts into packages.
- If a command has no CI and no manifest entry, list it as an Unknown; do not guess it.

## Review

Run the Sync comparison and change no file. Report every drift as `doc line → source line`, plus conflicts, Gaps, Unknowns, files with no owner, and rows you did not check [SWE-DOCS].

## Reorganize

Read [`references/catalog.md`](references/catalog.md) first; for a split, also [`references/bloat.md`](references/bloat.md).

- Move text without changing facts. One fact in two files → keep it with its owner and turn the other into a link.
- Update every reference to a moved, renamed, or deleted file in the same pass, then search to prove none is left.
- Decision records keep their numbers. Never merge or delete one; mark it superseded and link the replacement [ADR].

## Add-topic

Read [`references/catalog.md`](references/catalog.md), then write that one file, within its Role and outside its "Does not" column. Leave other files alone except the index that should link to it. When the user asks for the structure of `DESIGN.md` or `ROADMAP.md`, read [`references/design.md`](references/design.md) or [`references/roadmap.md`](references/roadmap.md) in full first.

## Before you finish

- Every written claim traces to a path read this session.
- Every relative link you wrote or moved resolves.
- No code or config changed unless asked.

A check that fails is reported as not done, with what is missing.

## Report

Lead with what changed or what is wrong. Then: files created / patched / moved, or skipped with the reason; the source path behind each claim; and the drifts, conflicts, Gaps, and Unknowns that a person must settle.

## Grounds

Bracketed IDs point to [references/sources.md](references/sources.md). Read it when asked why a rule holds or when a rule seems not to fit. Rules listed there as convention have no source.
