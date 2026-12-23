# Laptop internet down: Pi-hole gravity service fails

Laptop has no internet: its DNS points at the local Pi-hole (managed by
`lib/dns_config.sh`, `system/pihole/`), and the Pi-hole gravity service
does not start on the Pi-hole host. Screenshot was not captured; user
reports "pihole gravity service does not start" as the error.

This is a live-machine problem: the sandbox cannot reach the laptop or
the Pi-hole host, so it needs user-run diagnostics.

- [x] Get from the Pi-hole host: `systemctl status pihole-FTL`,
      `journalctl -u pihole-FTL -n 50`, `pihole -d` output, and whether
      `pihole -g` (gravity update) itself fails.
- [x] Get from the laptop: `resolvectl status` / `cat /etc/resolv.conf`
      to confirm the DNS server, and `ping` by IP (e.g. `ping 1.1.1.1`)
      to separate DNS failure from full connectivity loss.
- [x] Diagnose root cause (FTL not starting vs gravity.db corruption vs
      port 53 conflict) and fix on the host; if the repo's
      `system/pihole/` config or `lib/dns_config.sh` is implicated,
      fix it here.

## Questions

Repo-side review done 2026-12-12: `lib/dns_config.sh`, `lib/dns.sh`,
`system/pihole/` look consistent (upstream chain 53 -> 5335, gravity sync
inserts adlists and runs `pihole -g` once); no repo change obviously
causes a hang. The sandbox cannot reach the laptop or the Pi-hole host,
so the diagnosis needs this output.

From the Pi-hole host (the machine running Pi-hole):

1. `systemctl status pihole-FTL` and `journalctl -u pihole-FTL -n 50`
   (what does the unit report; any lock/error lines).
2. `ps aux | grep -i 'pihole\|unbound'` and `ss -tulpn | grep ':53 '`
   (is a stale pihole-FTL process or another daemon holding port 53).
3. What exactly was started that hangs forever, and which unit/file:
   `systemctl start pihole-FTL`? `pihole -g`? the gravity timer? Run
   `timeout 60 pihole -g; echo "exit=$?"` and report where it stops.
4. `df -h /etc/pihole /var/log /tmp` (a full disk makes gravity hang).
5. `sudo scripts/dns-check.sh` from a checkout of this repo (read-only
   chain check), or manually:
   `dig +time=2 +tries=1 archlinux.org @127.0.0.1 -p 53` and
   `dig +time=2 +tries=1 archlinux.org @127.0.0.1 -p 5335`.
6. `pihole -d` output (debug log path is enough if it is huge).

From the laptop:

7. `cat /etc/resolv.conf` and `resolvectl status` (which DNS server the
   laptop actually uses, and on which link).
8. `ping -c2 1.1.1.1` and `ping -c2 <pi-hole-host-ip>` (separates full
   connectivity loss from DNS-only failure).
9. Is the desktop's DNS also the Pi-hole host, or a different server?
   (Decides whether Pi-hole DNS is up at all or only the laptop path
   broke.)

## Resolution (2026-12-13, user output + live fix)

Key fact from the user: the desktop and the laptop each run their own
separate, unrelated Pi-hole instance. The broken chain was the laptop's
own local Pi-hole, not the desktop's.

Desktop (dill-turbo-pc, 192.168.1.2) — healthy: pihole-FTL and unbound
active since 2026-12-10; `scripts/dns-check.sh` reports 5 OK / 0 WARN /
0 FAIL; `dig archlinux.org` resolves via 127.0.0.1:53 and :5335; port
53 is held only by pihole-FTL. `pihole -g` without sudo exits 1 with a
root-privileges message (it does not hang), so the desktop was never
the broken piece.

Laptop — was broken, now fixed: /etc/resolv.conf points at 127.0.0.1
(its own Pi-hole + unbound chain, NetworkManager told not to manage the
file); `ping 1.1.1.1` worked (network fine) while `ping google.com`
failed with a temporary name-resolution error; switching resolv.conf to
1.1.1.1 restored everything. That isolates the failure to the laptop's
local Pi-hole/unbound chain not answering DNS queries. The user then
updated the dotfiles repo on the laptop, re-applied the Pi-hole config
(the installer's repair flow), and rebooted: everything works and stayed
working after reboot.

Root cause of the original breakage was not captured (no pre-fix
journalctl from the laptop), so it stays unconfirmed. If it recurs,
capture on the laptop before repairing: `sudo scripts/dns-check.sh`,
`journalctl -u pihole-FTL -n 50`, and `ss -tulpn | grep ':53 '`. No repo
change was needed: the existing repair flow already recovers the chain.

---
date: 2026-12-13
commit: `none`
files: `none`
done: Resolved 2026-12-13: the broken chain was the laptop's own separate Pi-hole (not the desktop's, which is healthy per dns-check 5 OK); user re-applied the repo's Pi-hole repair flow and rebooted, internet works and survived reboot. No repo change needed; findings and recurrence instructions recorded in the Resolution section.
notes: Also blocks live check 5 of task 020 (laptop single-monitor
  workspace variant) until fixed. Laptop runs an older dotfiles version.
  More from user: desktop network is fine; same dotfiles version worked on the laptop before; manual start of the service does nothing and hangs forever (infinite loading). Likely gravity.db corruption or FTL hang; needs host-side diagnostics (see subtasks).
  Blocked on user-run diagnostics: sandbox cannot reach the laptop or the Pi-hole host. Questions written under ## Questions in the task body (host: systemctl status/journalctl pihole-FTL, ps/ss for stale process or port-53 conflict, timeout 60 pihole -g, df -h, scripts/dns-check.sh, pihole -d; laptop: resolv.conf/resolvectl, ping by IP, whether desktop DNS is the same Pi-hole). Repo review 2026-12-12: lib/dns_config.sh, lib/dns.sh, system/pihole/ consistent, no repo change obviously causes the hang; fix likely host-side (stale FTL process, gravity.db lock/corruption, port 53 conflict, or full disk).
