# Dotfiles

Personal Arch Linux + Hyprland dotfiles; domain terms resolved here as they
come up (HDD power — task 192 spec; idle on/off — task 196 spec).

## Language

### Idle

**Idle profile**:
The dim, lock, screen-off and suspend timeouts applied together for one power
source — battery or AC. _Avoid_: idle config, idle settings

**Idle stage**:
One of the four timeout-driven actions the idle daemon takes as inactivity
grows: dim, lock, screen-off, suspend. _Avoid_: idle step, listener

### HDD power

**HDD**:
A whole block device whose sysfs rotational flag is 1 — the unit HDD power
management acts on.
_Avoid_: disk, hard drive

**Standby**:
The ATA low-power state with the spindle stopped; a disk reaches it when its
**spindown timer** expires or immediately through the power helper.
_Avoid_: spin-down, sleep

**Power state**:
One of active/idle, standby, sleeping, as reported for a disk by `hdparm -C`.

**Spindown timer**:
The per-disk idle period, in hdparm `-S` encoding, after which an **HDD**
enters **standby** on its own.
_Avoid_: timeout

**Drive identity**:
The stable `/dev/disk/by-id` name used as the key of every power-config
record, because device names shift between boots.
_Avoid_: device name
