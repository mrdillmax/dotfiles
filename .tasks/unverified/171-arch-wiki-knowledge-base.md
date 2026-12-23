# ArchWiki knowledge base under docs/agents

Tool-level facts live in docs/agents/tool-docs/ (stamped, verified
against installed versions). Arch-level knowledge this setup needs —
pacman semantics, install pitfalls, hardware and desktop prerequisites —
only exists upstream on the ArchWiki, so every session re-derives it.
Build a local, indexed knowledge base for agents: one search answers
Arch-level questions about this repo without a web round-trip.

Goal: docs/agents/arch-wiki/ holds one file per audited gap, each entry
summarized in English with stamped ArchWiki sources; INDEX.md lists
every entry and how to search it; the root AGENTS.md External options
section points agents at it. docs/agents/ and AGENTS.md are git-ignored,
so the deliverable is verified on disk, not committed.

- [x] Audit docs/arch-install.md, docs/system.md, docs/modules.md,
      docs/agents/tool-docs/, and the root AGENTS.md for gaps: topics
      this setup touches that no local file explains (candidates:
      pacman behavior, AUR/yay, bootloaders, GPU drivers, Hyprland
      prerequisites). Record every gap as one `notes:` line through
      `scripts/task-move.sh todo --notes`; the gap list is the
      completeness bar for the rest of the task.
- [x] For every gap: fetch the ArchWiki page(s), summarize what this
      repo needs, and verify any tool option against
      docs/agents/tool-docs/ or the installed version before writing
      it (AGENTS.md External options rule).
- [x] Write the entries: flat layout, one topic per file, stamp format
      `[version | date | source]` per docs/agents/tool-docs/INDEX.md;
      create docs/agents/arch-wiki/INDEX.md with a How-to-search
      section and one row per entry.
- [x] Add a pointer to the root AGENTS.md "External options and docs"
      source list: one trigger per branch (Arch-level question about
      this setup -> read arch-wiki INDEX.md first), leading word
      front-loaded, per docs/agents/harness.md conventions.
- [x] User-facing doc gaps found along the way: record in `notes:` and
      add a `personal/todo/` task when actionable; the KB stays
      agent-only.
- [x] `make lint`; the diff is empty (git-ignored paths), so review
      agents are skipped — verify every fact against its source and
      record it in `notes:`; move to `unverified` with `commit: none`
      and a check describing what to verify on disk.

---
date: 2026-12-19
commit: `none`
files: `docs/agents/arch-wiki/ (INDEX.md + 16 entries), AGENTS.md, personal/todo/178-user-doc-gaps-arch-wiki-audit.md, personal/todo/179-verify-early-microcode-loading.md`
check: 1. ls docs/agents/arch-wiki/ shows 17 files: INDEX.md plus 16 topic entries (pacman-sync, pacman-conflicts, pacnew-pacsave, pacman-keyring, pacman-database, aur-yay, multilib, bootloader-uefi, gpu-drivers, hyprland-prereqs, microcode, locale-time-keyboard, network-dns, audio-pipewire, btrfs-snapshots, rolling-updates).
  2. Spot-check two entries against sources: pacman-sync.md -Syu rule vs https://wiki.archlinux.org/title/Pacman (warning against pacman -Sy pkg); gpu-drivers.md vs packages/catalog.tsv:233-238.
  3. Root AGENTS.md "External options and docs" has the arch-wiki pointer paragraph after the numbered source list; an Arch-level question routes to docs/agents/arch-wiki/INDEX.md first.
  4. personal/todo/178 and 179 exist with their subtask checklists.
  5. make lint passes.
notes: audit A (user-facing docs) gap list = completeness bar:
  gap: pacman semantics (-Syu, --needed, groups, sync-first) - one-liner only at docs/arch-install.md:45
  gap: pacman conflicts/provides - nvidia stack variants catalog.tsv:223-238, warning lib/packages.sh:298
  gap: pacnew/pacsave handling - installer merges pacman.conf (lib/system.sh:219-290), no human doc
  gap: keyring/signature trust - AUR_GPG_FLAGS keyservers lib/common.sh:71-76, no doc
  gap: pacman db locking / concurrent pacman - bootstrap.sh:144, lib/packages.sh:297
  gap: AUR/yay - catalog does not flag AUR packages (~21 -bin/-git); concept only arch-install.md:61-65
  gap: multilib repo - automated lib/install.sh:705-716; lib32 purpose undocumented
  gap: bootloader/UEFI - efibootmgr, GRUB vs systemd-boot, grub-mkconfig pitfalls undocumented
  gap: GPU drivers/profiles - profiles/gpu/* + detect_gpu_profile undocumented; nvidia-580xx/open/lts/dkms choice
  gap: Hyprland prerequisites - uwsm/portals/xwayland catalog.tsv:141-149; libseat absent everywhere
  gap: microcode - no intel-ucode/amd-ucode install (lib/kernel.sh:18); deliberate or omission unstated
  gap: locale/time/keyboard - hardcoded us,ua (input-config.lua:9); timezone/time-sync undocumented
  gap: network/DNS - NM conf.d vs resolv.conf interaction unexplained (lib/dns.sh:119-120)
  gap: audio stack - pipewire/pulse alsa plugins, rtkit; wireplumber absent from catalog entirely
  gap: btrfs snapshots/rollback - snapper/snap-pac/grub-btrfs shipped; strategy undocumented
  gap: rolling-update policy - update-check UI + informant hook; cadence/partial-upgrade risk undocumented
  userdoc: catalog lacks AUR column; GPU profiles undefined; update workflow doc missing; hosts/ concept undocumented; backup manifest format undocumented
  note: topic users/sudo/wheel adequately covered - not a gap
  audit B (agent docs): tool-docs covers yay only at misc-tools.md:156-169, audio/nmcli are CLI-level only; NO coverage of pacman semantics, bootloader/efibootmgr, GPU drivers, microcode, resolv.conf, btrfs/snapper, multilib, pacman-keyring. Stamp format [version | date | source] per tool-docs/INDEX.md:18-31; INVENTORY.md stamps only per-tool versions (no pacman/Arch release). Root AGENTS.md External options section at :116-136. docs/agents/arch-wiki/ absent. Plan: one entry file per gap (16) + INDEX.md with How-to-search + pointer in AGENTS.md External options; stamps dated 2026-12-19, source = ArchWiki URL + installed pkg version where available.
  wiki fetch status: Pacman, System_maintenance, Arch_User_Repository, PipeWire, Snapper, Microcode, NetworkManager, GRUB, Locale wikitext saved to /tmp/opencode/archwiki/. Remaining 9 pages (NVIDIA, Hyprland, Pacnew subpage, Official repositories, Domain_name_resolution, pacman-key, System_time, Wireplumber, Xdg-desktop-portal) hit a persistent nginx 429 + TLS reset from the sandbox egress (first parallel burst triggered it); webfetch also transport-errors. Falling back to installed-version authorities per AGENTS.md External options rule: pacman DB (pacman -Si/-Qi), man pages, /etc/pacman.conf, downloaded wiki pages, repo code; stamps will cite those + date 2026-12-19. Will retry wiki before finishing if the ban lifts.
  verification pass done: every wiki anchor re-checked against fetched wikitext headings; fixed #Upgrade -> #What happens during package install/upgrade/removal (pacman-conflicts, pacnew-pacsave, pacman-database), keyring note -> "Failed to commit transaction (invalid or corrupted package)" error, dropped nonexistent #AUR helpers anchor, grub-mkconfig -> #Generate the main configuration file, NM -> #/etc/resolv.conf + #DNS management + #Unmanaged /etc/resolv.conf, System_maintenance -> #Avoid certain pacman commands / #Act on alerts during an upgrade / #Revert broken updates / #Read before upgrading the system.
  man NetworkManager.conf(5): rc-manager value unmanaged = "don't touch /etc/resolv.conf"; this build default symlink; dns=none forces unmanaged — repo's rc-manager=unmanaged + dns=none pair is consistent; host /etc/NetworkManager/conf.d/rc-manager.conf installed with rc-manager=unmanaged.
  repo citations verified directly: bootstrap.sh:34,50,117,144; lib/dns.sh:113-114; lib/system.sh:58,68-70,72-80,244-253; lib/install.sh:705-716; lib/secrets.sh:122-125; lib/restore.sh:261-273; lib/monitors.sh:39-67; system/networkmanager/{dns,rc-manager}.conf; system/resolv.conf; docs/modules.md:12,38; docs/arch-install.md:30; tool-docs misc-tools.md:156-177, gamescope.md:39-44; fixed two cross-refs (gtk-theming.md:126 -> INDEX.md:126; audio.md:109-114 -> INDEX.md:109-114).
  wiki pages still unfetched (nginx 429 burst from the sandbox egress on 2026-12-19): NVIDIA, Hyprland, Pacman/Pacnew and Pacsave, Official repositories (multilib), Domain name resolution, System_time, Wireplumber, Xdg-desktop-portal, pacman-key — each entry header says NOT fetched and cites man/pacman-DB/repo instead; retry the wiki when the rate limit lifts.
  deliverable: 17 files under docs/agents/arch-wiki/ + AGENTS.md pointer (one trigger, front-loaded); todo tasks 178 (user-doc gaps: AUR column, GPU profiles, update routine, hosts/, backup manifest) and 179 (verify early microcode loading: intel-ucode installed, repo ships no ucode, grub.cfg 0600 unreadable in sandbox) created; make lint ok (run before and after anchor fixes); commit none — all deliverable paths git-ignored.
