# NetworkManager and DNS resolution

How NetworkManager decides who owns `/etc/resolv.conf`, and how this repo's
Pi-hole/Unbound chain takes ownership.

Verified 2026-12-19 against networkmanager 1.58.1-3 and wiki/NetworkManager
(fetched). The wiki page `Domain name resolution` (resolv.conf format) was
NOT fetched 2026-12-19 (rate limit).

## How NM manages /etc/resolv.conf

- NM's resolv.conf management mode is the `main.rc-manager` setting; the
  `networkmanager` package sets it to `symlink` (upstream default: `auto`).
  Setting and values are documented in NetworkManager.conf(5); this build's
  default is `symlink`.
  [1.58.1-3 | 2026-12-19 | wiki/NetworkManager#/etc/resolv.conf; man NetworkManager.conf(5)]
- When `/etc/resolv.conf` is a symlink to a systemd-resolved stub
  (`/run/systemd/resolve/stub-resolv.conf` etc.), NM chooses
  systemd-resolved automatically; with `rc-manager=resolvconf` it drives
  openresolv instead (and that combination must not be used with
  systemd-resolved). [1.58.1-3 | 2026-12-19 | wiki/NetworkManager#DNS management]
- Wiki "Unmanaged /etc/resolv.conf" recipe: set `main.dns=none` in a
  conf.d drop-in (optionally also `main.systemd-resolved=false`), remove a
  broken symlink, then create a regular `/etc/resolv.conf` file; with
  `dns=none` NM ignores rc-manager and always acts unmanaged. The
  `unmanaged` rc-manager value itself means "don't touch
  /etc/resolv.conf". [1.58.1-3 | 2026-12-19 |
  wiki/NetworkManager#Unmanaged /etc/resolv.conf; man NetworkManager.conf(5)]
- Config layering: global `/etc/NetworkManager/NetworkManager.conf`,
  drop-ins in `/etc/NetworkManager/conf.d/` (usually none needed).
  [1.58.1-3 | 2026-12-19 | wiki/NetworkManager#Configuration]

## Repo behavior: the Pi-hole/Unbound chain takes over

- The repo ships its own conf.d drop-ins from the `system/` tree:
  `system/networkmanager/rc-manager.conf` (`[main] rc-manager=unmanaged` —
  "Do not let NetworkManager rewrite /etc/resolv.conf") and
  `system/networkmanager/dns.conf` (`[main] dns=none` — DNS is managed by
  Pi-hole/Unbound); both install only together with Pi-hole/Unbound.
  [repo system/networkmanager/*.conf; lib/system.sh:68-69]
- `system/resolv.conf` is then a static file: `nameserver 127.0.0.1`
  (Pi-hole listening locally), installed to `/etc/resolv.conf`.
  [repo system/resolv.conf; lib/system.sh:70]
- DNS safety net: while the resolver chain is unhealthy, `lib/dns.sh`
  refuses to replace `/etc/resolv.conf`,
  `/etc/NetworkManager/conf.d/{dns,rc-manager}.conf`, `/etc/pihole/*`,
  `/etc/unbound/*`, `/etc/dnsmasq.d/*` (`dns_is_dns_file`).
  [repo lib/dns.sh:113-131]
- Pi-hole packages in the catalog (all `default=yes`, role main/pkg):
  `pi-hole-core`, `pi-hole-ftl-bin`, `pi-hole-web` — the `pi-hole-*` names
  are AUR (see `aur-yay.md`). [repo packages/catalog.tsv:163-165]
- NM CLI-level commands (device/connection/radio): `../tool-docs/nmcli.md`.
