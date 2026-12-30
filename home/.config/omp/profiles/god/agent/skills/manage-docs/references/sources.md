## Sources

Reached and checked on 2026-12-04. When a rule in the skill and a source disagree, re-read the source and report the disagreement.

| ID | Source | What it supports |
|---|---|---|
| SWE-DOCS | Winters, Manshreck, Wright (eds.), *Software Engineering at Google*, O'Reilly, 2020, ch. 10 "Documentation". https://abseil.io/resources/swe-book/html/ch10.html | Every document needs an owner; ownerless documents go stale. When documents conflict, pick the canonical one and consolidate or deprecate the rest. Keep documents beside the code. One purpose per document. Freshness dates. Delete obsolete documents or mark them deprecated with a pointer |
| DIATAXIS | Procida, *Diátaxis* and "How to use Diátaxis". https://diataxis.fr/how-to-use-diataxis/ | The structure is a map, not a plan: never create empty structure to fill later. Improve one step at a time instead of rebuilding everything |
| C4 | Brown, *The C4 model*, "Diagrams". https://c4model.com/diagrams | Not every level is needed; most teams are served by system context and container diagrams. Grounds for the minimal profile and for diagrams only when they carry the file's job |
| AGENTS-MD | *AGENTS.md*. https://agents.md/ | README is for humans; AGENTS.md holds build and test commands, conventions, and testing instructions for agents. In a monorepo the nearest AGENTS.md wins. An explicit instruction in chat overrides the file |
| DOCS-AS-CODE | Holscher and Write the Docs, "Docs as Code". https://www.writethedocs.org/guide/docs-as-code/ | Documentation uses the same tools as code: issue tracker, version control, plain text, review, automated tests. Grounds for syncing per change set |
| ADR | Nygard, "Documenting Architecture Decisions", 2011. https://cognitect.com/blog/2011/11/15/documenting-architecture-decisions | Decision records are numbered and never reused; a reversed decision stays in place, marked superseded, with a reference to its replacement |

## Conventions (no source)

- The source ranking (CI > manifest > comments; code > README).
- The order of the routes, the one-question fallback, and stopping when nobody can answer.
- Asking when a requirement disagrees with the code, instead of letting the code win.
- Never treating an external URL as a runtime source.
- Placing files by purpose alone. SWE-DOCS also asks each document to name its primary audience.
