# Domain Docs

**Layout:** Single-context.

- `GLOSSARY.md` at repo root: shared vocabulary for the project
- `docs/adr/`: Architecture Decision Records

## Consumer rules

Skills read these files to understand the domain:
- `grill-with-docs` writes to `GLOSSARY.md` and creates ADRs
- `to-spec` and `to-tickets` read the glossary for consistent vocabulary
- `implement` and `code-review` respect ADRs in the area they're touching

## ADR format

ADRs live in `docs/adr/` with sequential numbering: `0001-decision-name.md`.

Each ADR has:
- **Status:** Proposed / Accepted / Deprecated
- **Context:** What problem are we solving?
- **Decision:** What did we decide?
- **Consequences:** What are the tradeoffs?