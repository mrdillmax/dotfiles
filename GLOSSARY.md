# Dotfiles

Personal Arch Linux + Hyprland dotfiles; storage and power terms resolved
here by the HDD power management work (task 192 spec).

## Language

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
