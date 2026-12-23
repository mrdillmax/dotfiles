# HDD power: disk settings in Configuration

**What to build:** the Configuration page grows rows to enable or disable
each rotational disk and to pick its spindown preset, plus one global
default record for disks without their own entry; saving writes the root
config atomically and applies the change immediately. Spec: task 192.

**Blocked by:** 194 (HDD power: Disks page in rofi).

**Status:** ready-for-agent

- [ ] Per-disk rows expose enabled/disabled and the preset list 10 min,
      20 min, 30 min, 60 min, off, mapped to hdparm -S values 120, 240, 241,
      242, 0; the global default row edits the default record.
- [ ] Saving rewrites the config atomically (temp file plus move in the
      config directory) and applies the new settings to the affected disk at
      once; settings survive reboot via the udev rule.
- [ ] Invalid presets or disabled disks produce a notification, never a
      terminal or a silent failure.
- [ ] The rows render through the existing control-center page seam and are
      covered by a test with stubbed sudo and notification tools.
- [ ] `make lint` and the matching tests pass; one mutation check recorded
      in notes.
