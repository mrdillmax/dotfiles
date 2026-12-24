# Remove orphaned LazyDocker launcher

The orphaned LazyDocker `.desktop` launcher and its tool-doc references are
removed; the catalog guard that keeps Docker packages out stays.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [ ] `lazydocker.desktop` removed from `modules/control-center/.local/share/applications/`.
- [ ] LazyDocker-as-a-live-kitty-caller references removed from `docs/agents/tool-docs/kitty.md` and `INDEX.md`.
- [ ] The `tests/catalog.sh` Docker-absence guard stays untouched and passing.
- [ ] A file-absence assertion added to an existing test.
- [ ] `make lint` and the matching test pass.
