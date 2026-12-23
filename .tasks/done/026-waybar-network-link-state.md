# waybar: distinguish a connected link from a working internet connection

---
date: 2026-11-28
commit: `8eb9b86`
files: `modules/waybar/home/.local/bin/waybar-network.sh`, `tests/waybar-monitor.sh`
done: three states work correctly — online (Wi-Fi/Ethernet icon), no-internet (warning icon, orange), offline (broken link icon, orange); nmcli connectivity check returns "limited" which is correctly treated as no-internet
