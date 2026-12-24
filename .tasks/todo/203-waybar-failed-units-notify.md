# Waybar failed-units badge posts notification

Clicking the waybar failed-units badge posts a critical notification listing the
failed units (or "no failed units") instead of opening a terminal window.

Blocked by: none. Spec: 200. Status: ready-for-agent.

- [ ] The `config.jsonc` failed-units on-click posts a notification and carries no terminal reference.
- [ ] The notification uses critical urgency; the body lists the failed units, or states there are none.
- [ ] `tests/waybar-update.sh` extended: a jq assertion that the on-click no longer references a terminal and posts a notification; the stub harness proves the notification fires.
- [ ] Mutation check recorded in the task notes.
- [ ] `make lint` and `./tests/run.sh waybar-update` pass.
