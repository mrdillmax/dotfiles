# Domain Docs

How the engineering skills should consume this repo's domain documentation when exploring the codebase.

## Before exploring, read these

- **`GLOSSARY.md`** at the repo root: name domain concepts with the terms it defines; don't drift to synonyms it avoids.
- **`docs/adr/`**: read ADRs that touch the area you're about to work in; if your output contradicts one, surface it explicitly rather than silently overriding.

This repo is single-context: one `GLOSSARY.md` plus `docs/adr/` at the root, no `GLOSSARY-MAP.md`. If a file is missing, proceed silently — the `domain-modeling` skill (via `@grill-with-docs`) creates it lazily when a term or decision actually gets resolved.
