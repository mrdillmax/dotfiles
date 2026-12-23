# External dotfiles: comprehensive repo search and inventory

Find every notable Hyprland/Wayland dotfiles repository worth analyzing and
record the inventory. Research only; no repo changes.

- [x] Search GitHub broadly for good Hyprland (and related Wayland) dotfiles:
      star counts, activity, license, distinctive ideas; do not limit the
      search to the wiki list below
- [x] Verify each candidate repo exists and note: URL, author, stars, last
      activity, license, one-line "what is special about it"
- [x] Write the inventory to `personal/external-dotfiles-inventory.md`
- [x] Create one analysis task per repo in `personal/todo/` (id after 080,
      before 099),
      ordered by interest, each with its URL in the body; dependency on 080
      recorded in their notes
- [x] Present the shortlist to the user and move this task to `blocked/`
      with `--notes` saying it waits for the user's confirmation of the list

Seed list from https://wiki.hypr.land/getting-started/preconfigured-setups/
(URLs to verify; the search must go well beyond this list):

- Omarchy (DHH) — website only on the wiki page; find the repo
- ML4W (Stephan Raabe) — wiki gives Website/GitHub/YouTube links
- end-4 dotfiles — github.com/end-4/dots-hyprland
- HyDE (HyDE Project) — github.com/HyDE-Project/HyDE
- Dank Linux (DankMaterialShell) — wiki gives Website/GitHub
- fufexan/dotfiles — github.com/fufexan/dotfiles
- coffebar/dotfiles — github.com/coffebar/dotfiles
- Notable but outdated per the wiki: JaKooLit, linuxmobile/hyprland-dots,
  flick0/dotfiles, 1amSimp1e/dots, notusknot/dotfiles-nix

Notes: part of the external-dotfiles analysis chain: 080 (this, search) ->
       081-098 (per-repo analysis, created by this task) -> 099 (integration
       candidates, presented to the user, implementation tasks created only
       after approval). The user provided the wiki list above verbatim and
       asked for a much wider search; even the smallest possible changes
       count. Runs independent of code tasks; the installer-related part of
       099 must be read against the stow-migration decision (074) notes.

---
date: 2026-12-20
notes: Waits for the user's confirmation of the repo list. Inventory: personal/external-dotfiles-inventory.md — every candidate verified via the GitHub API on 2026-12-20; all wiki seeds dispositioned (flick0/dotfiles 404; DMS moved to duxlabs-dev/dux-shell; JaKooLit stalled 2026-02 with active LinuxBeginnings successor). 13 analysis tasks created as 086-098 in personal/todo/ (081-085 already used in done/), ordered by interest, each with its repo URL and the 080 dependency in notes; findings land in personal/external-dotfiles/<slug>.md. If the user rejects or edits the list, adjust the tasks and inventory before running them.
  Empty diff (git-ignored personal/ files only): code-review agents skipped per AGENTS.md; verified instead — every repo checked against the GitHub REST API on 2026-12-20 (stars/license/archived/pushed_at), wiki seed links fetched from wiki.hypr.land, cross-referenced with 079 rice-research-insights (its star figures are older; API values used). make lint ok; scripts/check-task-files.sh ok.
