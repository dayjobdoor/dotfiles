## Catalog (which files exist, what each owns)

Terms and routes live in `SKILL.md`; this file only names files.

### Minimal profile (omission is default)

Three files unless a condition below holds.

- `./AGENTS.md` (default layout only; see table below)
- `./docs/requirements.md` (required)
- `./docs/architecture.md` (required)

Add only when:

- ≥2 actors with different failures → `product.md`
- UI → `DESIGN.md`
- Operations is how the product is run (on-call, deploy, watch) → `maintenance.md`
- Lint/format **gates** beyond the default formatter → `pattern.md` (formatter-only → skip)
- External review agent reviews PRs → thin `REVIEW.md` (+ let the tool ingest `docs/**` so links resolve). No review agent → skip
- Rejected technical options exist → `tech.md`
- Threats, secrets, or permissions someone owns → `security.md`
- Numbered requirements that tests prove → `testing.md`
- A known pitfall or an unresolved docs↔code disagreement → `problems.md`
- Pointers people need before searching → `references.md`
- Dated milestones that issues do not own → `ROADMAP.md`
- Forbidden paths overflow architecture → `directory.md`
- More than ~6 docs files **and** navigation fails → `guidance.md`

| AGENTS.md | Handling |
|---|---|
| Default layout | Required; content per "Write into AGENTS.md" |
| Already exists | Do not overwrite. Ask only before appending update rules |
| Single-layer / no-AGENTS policy | Do not force. One question: where is the agreed reading order? |

### File contract (creation = Minimal profile)

| File | Role | Does not |
|---|---|---|
| `./AGENTS.md` | Short bans, reading order, update rules, build/test command quotes | Long spec / quality prose (second `docs/`) |
| `./REVIEW.md` | Review-agent guidance: scrutiny areas, ignore list, review language | Restating `security.md` / `problems.md` / `pattern.md` — link instead |
| `./docs/requirements.md` | What ships / does not, how done looks | How it works, schedules |
| `./docs/architecture.md` | Duties, data flow, schemas (intent) | Tech picks, path names, appearance |
| `./docs/product.md` | Jobs and failures per actor | Single-actor acceptance, screens, threats |
| `./docs/testing.md` | Which test proves which requirement | Bare test-path list |
| `./docs/tech.md` | Why this stack, constraints, rejected options | Layer diagrams, data flow |
| `./docs/directory.md` | Allowed names, forbidden paths | Tree dumps |
| `./docs/pattern.md` | Lint/format quality design (tools, gates, why, what is not linted) | Indent/quotes, pasted config |
| `./docs/security.md` | Threats, secrets, permissions | Deploy, jobs |
| `./docs/problems.md` | Pitfalls, known docs↔code drift | Restating AGENTS bans |
| `./docs/references.md` | Pointers before searching | Copied bodies |
| `./docs/maintenance.md` | Deploy, config, monitoring | App design, threat source |
| `./docs/guidance.md` | Index when the tree is large | Spec source; never `docs/README.md` |
| `./DESIGN.md` | What is seen / operated | State, data flow; logo-to-3D headings without source |
| `./ROADMAP.md` | What / when / how far (**or** issues, one side) | Duplicating requirements; undated horizon buckets |
| `./docs/archive/` (optional) | Retired docs kept for history | Live intent; second spec source |
| `README` / `CONTRIBUTING` | Human door; runtime quotes only (see "Where things live" in `SKILL.md`) | Intent source; root scripts copied into every package |

Diagrams only when they carry the file's job. Duplicate tables: link. Split only per [`bloat.md`](bloat.md); add `guidance.md` only per the Minimal profile.

`docs/tasks.md` and `docs/README.md` stay outside the contract: live work belongs in issues or `ROADMAP.md`, and the index is `guidance.md`.

**`docs/archive/`:** Create only when the user asks or the tree already has one. Archived files are not intent sources; Sync and navigation ignore them.

### Write into AGENTS.md

Keep this block short.

- Read `AGENTS.md` → matching `docs/*` only
- Intent in `docs/`; runtime facts in code. A wrong quote → fix the doc; a requirement that disagrees with the code → ask
- Requirement add/remove is human except factual drift sync
