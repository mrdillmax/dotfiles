# control-center: nmcli -t escaping breaks Wi-Fi SSIDs containing : or \

`nmcli -t` escapes `:` and `\` inside field values by default (`man nmcli`,
`-e | --escape`, "If omitted, default is yes"). The Wi-Fi picker lists the
escaped SSID (`Home\:Net`) and `wifi_connect` passes that string straight to
`nmcli device wifi connect`, so SSIDs containing `:` or `\` cannot be
connected from the control center: nmcli looks for a network literally named
`Home\:Net` and fails. The SECURITY lookup added by task 072
(`awk -F:` on `-t -f SSID,SECURITY` output) splits at the escaped colon and
never matches, so it treats such secured networks as open — it only degrades
to the pre-existing connect failure, which is why 072 kept it.

## Goal

Picking a Wi-Fi network whose SSID contains `:` or `\` connects (asking for
the password when secured) using the real SSID, not the escaped form.

## Subtasks

- [x] Verify against the real nmcli how such an SSID renders in `-t` list
      output and what `device wifi connect` needs (a stub cannot prove the
      format); check whether newlines in SSIDs are escaped too
- [x] Unescape the picked SSID for the connect command and make the SECURITY
      lookup escape-safe (escaping should leave the field separator as the
      last unescaped colon in an SSID,SECURITY line — verify, then use it)
- [x] Leave a one-line comment at the `nmcli -t` parse sites in
      dotfiles-control-center (SSID list, SECURITY lookup, device status,
      connection show) pointing at this task — the escaping gotcha is
      invisible at the code sites (retro of task 072)
- [x] Cover with a colon/backslash SSID stub case in tests/control-center.sh
- [x] make lint + ./tests/run.sh; mutation check; code-review; commit;
      move to unverified

---
date: 2026-12-19
commit: `63a49df`
files: `modules/control-center/.local/bin/dotfiles-control-center, tests/control-center.sh`
check: 1. After ./install.sh: control center -> Wi-Fi -> Connect -> pick a normal network still connects (or asks for the password when secured) — no regression on the plain path.
  2. If a network whose SSID contains : or \ appears in the list: picking it connects under the real SSID (a secured one asks for the password); before the fix nmcli looked for the escaped name and failed.
notes: Found during the task 072 code review (Standards and Spec subagents
       both flagged the awk -F: lookup). Kept out of 072: fixing only the
       lookup has no user-visible effect while the picker/connect path stays
       broken — the fix is end-to-end. The old --ask flow failed the same
       way, so 072 is not a regression here.
  failed rc=0, see personal/logs/135-control-center-ssid-escaping.log
  Verified escaping against NM 1.58.1 source (src/nmcli/utils.c, _print_do, installed nmcli 1.58.1-3): terse mode escapes only ":" and "\\" with a backslash; newlines are NOT escaped, so a newline SSID still splits the list - out of scope. `device wifi connect` takes the SSID as a plain argv, so the unescaped form is what it needs. Plan: keep default escaping, unescape the picked SSID (sed s/\\\\(.)/\\1/g) for connect + NAME comparison, SECURITY lookup splits at the last colon (colons in the SSID are escaped, SECURITY has none), pass the escaped pick via ENVIRON (awk -v would eat backslashes). connection show NAME is escaped too - unescape it for the saved-profile check.
  Implemented: nmcli_field_unescape (sed s/\\\\(.)/\\1/g) for the picked SSID and the connection show NAME list; SECURITY lookup splits at the last colon and compares the escaped pick via ENVIRON (awk -v eats backslashes); comments at all five terse parse sites. Three new stub tests (colon secured, backslash open, saved colon profile). make lint ok; tests/control-center.sh 113 passed 0 failed. Mutation check (sed body -> cat, bash -n ok): red 110/3 with the three task-135 FAILs, clean restore, green 113/0.
  Standards review: no hard violations; fixed its finding 2 - the run_terminal tripwire in the three new tests is now asserted ([[ ! -e wc2-terminal ]]) and cleaned in the rm -f lines; the repeated six-function stub block mirrors the existing task-072 blocks (kept). ./tests/run.sh control-center: 134 passed 0 failed before the tripwire fix; after: control-center.sh 113 passed 0 failed.
