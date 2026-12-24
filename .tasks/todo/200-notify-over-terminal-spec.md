# Notify over terminal

Status: ready-for-agent (the local tracker has no labels; this line carries the triage state).

## Problem Statement

When a desktop user triggers an informational or maintenance action from the
control center or waybar, a terminal (kitty) window pops up just to show output
or to run a lightweight command. For status reads (lid state, monitor-profile
state, failed systemd units) and for light actions (pulling the dotfiles repo,
applying spicetify), the terminal window is more disruptive than the information
is useful: it steals focus, covers the work underneath, and must be closed by
hand. The user wants these console pops gone, replaced by desktop notifications,
while keeping intentional terminal use intact.

## Solution

Replace terminal popups with dunst notifications only where the action is a
status read or a fire-and-forget light command that needs no password:

- Status reads (lid state, monitor-profile state, failed units) run the command
  and post its output as a notification instead of opening a terminal.
- Password-free actions (repo pull, spicetify apply) run headless in the
  background and post a result notification (success or failure) instead of
  opening a terminal.
- Failures post a critical (sticky) notification.

Everything else keeps the terminal: intentional terminal launches (open-terminal
keybind, process-manager keybind, four-finger gesture, LazyDocker launcher
entry), degraded fallbacks that fire only when a GUI tool is absent (system-info
fastfetch, audio wpctl/pactl when no mixer exists), every password-requiring
action (cache clean, system update, mirror refresh, waybar update badge), and
every interactive tool (editor, tide configure, mouse tuning, fzf pickers,
package operations, sync/installer, autostart picker).

Remove the orphaned LazyDocker desktop launcher and its stale doc references.

## User Stories

1. As a desktop user, I want a lid-state check to arrive as a notification
   instead of a terminal window, so that I can read the state without leaving
   my current work.
2. As a desktop user, I want a monitor-profile state check to arrive as a
   notification, so that I can confirm the active profile without a terminal
   pop-up.
3. As a desktop user, I want clicking the waybar failed-units badge to post a
   notification listing the failed units, so that I can see the failures without
   a terminal opening.
4. As a desktop user, I want an empty failure list reported as a clear "no
   failed units" notification, so that I know the check ran and found nothing.
5. As a desktop user, I want a dotfiles repo pull triggered from the control
   center to run in the background and notify me of the result, so that no
   terminal pops up for a fast-forward.
6. As a desktop user, I want spicetify apply triggered from the control center
   to run headless and notify me of the result, so that light maintenance does
   not open a terminal.
7. As a desktop user, I want a failed pull or spicetify apply to arrive as a
   sticky critical notification that tells me to open a terminal, so that I know
   a conflict or error needs interactive resolution.
8. As a desktop user, I want failures visually distinct (critical urgency) from
   ordinary notifications, so that I notice them at a glance.
9. As a desktop user, I want the intentional terminal keybinds (open terminal,
   process manager, four-finger gesture) left untouched, so that a terminal is
   still one keystroke away when I actually want one.
10. As a desktop user, I want system-info and audio checks to keep using a
    terminal when they are the fallback path, so that a degraded setup still
    gives me the full interactive output.
11. As a desktop user, I want every password-requiring action (system update,
    mirror refresh, cache clean, waybar update badge) to keep the terminal, so
    that sudo prompts stay interactive and never fail silently headless.
12. As a desktop user, I want interactive tools (editor, tide configure, mouse
    tuning, fzf pickers, package operations, sync, installer, autostart picker)
    to keep the terminal, so that prompts and TUIs keep working.
13. As a desktop user, I want notifications to carry the same app-name styling
    as existing notifications, so that they feel native to the current setup.
14. As a desktop user, I want the orphaned LazyDocker launcher removed, so that a
    stale entry I deleted months ago no longer lingers in the repo or launcher.
15. As a maintainer, I want the docs to stop referencing LazyDocker as a live
    kitty caller, so that the tool docs do not misrepresent the repo.
16. As a maintainer, I want the catalog guard that asserts Docker packages are
    absent to remain, so that the removal stays enforced.

## Implementation Decisions

- Notification transport reuses each module's existing helper: the control
  center's `notify()` (dunstify → notify-send → stdout fallback) and the
  repo-wide `notify-send -a <App>` pattern. No new notification library and no
  clickable actions (the repo has no `dunstify -A` precedent; none is added).
- Failure notifications set critical urgency (dunst `urgency_critical`, sticky
  timeout) through the helper; the control-center helper gains an optional
  urgency argument defaulting to normal. Ordinary reads use normal urgency.
- Status-read actions capture the command's stdout and post it as the
  notification body (dunstrc already sets `markup = full`); long output is
  truncated to fit.
- Headless actions run detached (setsid/background, matching how the control
  center already launches GUI tools), capture exit status and an output tail,
  and post a success or failure notification. A non-zero exit posts a critical
  notification advising the user to open a terminal for interactive resolution.
- The failed-units waybar on-click changes from launching a terminal to posting
  a notification, kept as a single config command (no new script file; the
  existing jq-based config assertion in the waybar update test is the seam).
- Remove the orphaned LazyDocker `.desktop` launcher and its references in the
  tool docs; keep the catalog guard test that asserts Docker packages are gone.
- Untouched: intentional terminal keybinds/gestures, the fastfetch and
  wpctl/pactl fallbacks, all sudo actions, and all interactive tools.

## Testing Decisions

- A good test asserts external behavior only: a notification is posted (stubbed
  dunstify/notify-send log) and a terminal is NOT launched (stubbed kitty log
  stays empty) — not internal implementation.
- Seam 1 — `tests/control-center.sh` (existing; sources the control-center
  script, stubs tools, calls page functions): extend to cover lid state and
  monitor state (assert notify log written, kitty log empty) and repo pull plus
  spicetify apply (assert headless run + result notification, no terminal).
- Seam 2 — `tests/waybar-update.sh` (existing; already jq-asserts the waybar
  config.jsonc on-click): extend to assert the failed-units on-click no longer
  references a terminal and posts a notification instead.
- LazyDocker removal asserted as file absence in an existing test.
- Prior art: the stub harness in `tests/waybar-update.sh` (pacman/yay/sudo/kitty
  stubs logged to files) and `tests/control-center.sh` (pick_icon stub + sourced
  functions). Each new assertion carries a mutation check per `tests/AGENTS.md`
  (break behavior → red, restore → green, recorded in the task notes).

## Out of Scope

- Redesigning the notification system (dunst config, themes, icons) — the
  existing setup is reused as-is.
- Adding clickable/action notifications anywhere.
- Changing intentional terminal keybinds, gestures, the process manager, or
  LazyDocker as a concept.
- Changing sudo actions, interactive tools, or the fallback terminal paths
  (fastfetch, wpctl/pactl).
- The installer's `TERMINAL_APP`/kdeglobals terminal-selection plumbing (not a
  pop-up).

## Further Notes

- A grilling session (Q1–Q13) settled the scope: replace only status reads and
  password-free actions; keep everything else. An external-model consultation was
  considered, but no question cleared the "not in the repo + not answerable by
  the user" bar, so none was sent.
- The LazyDocker `.desktop` is an orphan from the "drop Docker" commit that
  removed the catalog rows, the menu entry, and the guard test but missed the
  standalone launcher; a later stow-layout restructure carried it forward. It is
  dormant because `TryExec` hides the entry when the binary is absent.
- No ADR is warranted: the decision is reversible, and the trade-off
  (notification vs terminal for status reads) is captured here in the spec.
