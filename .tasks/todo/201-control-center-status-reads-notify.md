# Control-center status reads post notifications

Picking **Lid status** (lid page) or **Monitor → Status** in the control center
runs the status command and posts its output as a desktop notification instead
of opening a terminal window.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [ ] "Lid status" posts a notification carrying `lid-handler.sh status` output; no terminal window opens.
- [ ] "Monitor → Status" posts a notification carrying `monitor-profiles.sh status` output; no terminal opens.
- [ ] Both notifications go through the existing `notify()` helper (app-name styling) at normal urgency.
- [ ] `tests/control-center.sh` extended: stub the notifier and kitty, drive both actions, assert the notify log is written and the kitty log stays empty.
- [ ] Mutation check recorded in the task notes (red on regression, green on restore).
- [ ] `make lint` and `./tests/run.sh control-center` pass.
