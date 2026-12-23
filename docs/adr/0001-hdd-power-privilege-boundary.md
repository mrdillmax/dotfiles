# HDD power privilege boundary is a validating root helper, not sudoers on hdparm

`hdparm` needs root, and the rofi actions must not open a terminal, so the
installer grants `%wheel` NOPASSWD for one root-owned helper binary instead
of for `hdparm`: sudoers argument patterns are globs, so a tight-looking
`hdparm -y *` would also match dangerous trailing flags, and device names
shift between boots. The helper validates every argument (by-id existence,
whole rotational disk, timer range) and exec's `hdparm` with a fixed vector;
the udev rule invokes the same binary as root on device events.

## Considered Options

- Sudoers globs per operation on `hdparm` directly: rejected — the glob
  swallows trailing flags and cannot express stable device sets.
- A polkit rule for `hdparm`: rejected — no polkit precedent in the repo and
  more machinery than one sudoers line.
- `sudo` in a held terminal (existing pacman/reflector pattern): rejected —
  the user wants results as notifications, never a terminal.
