# Control-center passwordless actions run headless and report by notification

**Pull repo** and **Spicetify** in the control center run detached in the
background and post a result notification (success, or a critical failure that
points at a terminal) instead of opening a terminal window.

Blocked by: none (runs after 201; shared test file, not a hard dependency).
Spec: 200. Status: ready-for-agent.

- [ ] Prefactor first: `notify()` gains an optional urgency argument, default normal; existing callers unchanged.
- [ ] "Pull repo" runs `git pull --ff-only` detached and posts a result notification; no terminal opens.
- [ ] "Spicetify" runs `spicetify backup apply` detached and posts a result notification; no terminal opens.
- [ ] A non-zero exit posts a critical notification advising the user to open a terminal for interactive resolution.
- [ ] `tests/control-center.sh` extended: stub git/spicetify/notifier/kitty; assert the command ran, a result notification posted, and the kitty log stays empty; cover the failure path posting critical.
- [ ] Mutation check recorded in the task notes.
- [ ] `make lint` and `./tests/run.sh control-center` pass.
