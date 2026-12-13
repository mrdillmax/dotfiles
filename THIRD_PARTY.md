# Third-party material

This repository contains configuration files adapted from upstream projects.
Those files keep their original licenses. The rest of the repository is
MIT-licensed; see [LICENSE](LICENSE).

## Bundled artwork

`assets/cursors/win11-concept-cursors`: Xcursor conversion of "Windows 11
Cursors Concept" by jepriCreations
(https://jepricreations.com/products/w11-cursor-concept-free/). Original
artwork © jepriCreations. Converted for Linux by mrdillmax. Will be removed on
request of the original author.

## MIT

| Path | Source | Copyright |
|------|--------|-----------|
| `modules/matugen/home/.config/matugen/templates/`: btop.theme, firefox-colors.css, kde_scheme.colors, micro.micro, obsidian.css, qt_palette.conf, rofi.rasi, spicetify.ini, telegram.tdesktop-palette, waybar.css | [InioX/matugen-themes](https://github.com/InioX/matugen-themes) @ 81dbb64 | Copyright (c) 2011-2025 The Bootstrap Authors |
| `modules/apps/home/.config/mozilla/firefox/@FIREFOX_PROFILE_DIR@/chrome/websites/`: bitwarden.css, github.css, youtube.css | [InioX/matugen-themes](https://github.com/InioX/matugen-themes) @ 81dbb64 | Copyright (c) 2011-2025 The Bootstrap Authors |
| `modules/matugen/home/.config/matugen/templates/midnight.css` | [refact0r/midnight-discord](https://github.com/refact0r/midnight-discord) | Copyright (c) 2025 refact0r |
| `modules/matugen/home/.config/matugen/templates/system24.css` | [refact0r/system24](https://github.com/refact0r/system24) | Copyright (c) 2025 refact0r |
| `modules/apps/home/.config/spicetify/Themes/Sleek/user.css` | [spicetify/spicetify-themes](https://github.com/spicetify/spicetify-themes) | Copyright (c) 2019 morpheusthewhite |
| `system/grub/themes/win-tux-dualboot-fullscreen/`: theme.txt, background.png, icons/, converted pf2 fonts | [Harshil-Anuwadia/wintux-dualboot-grub-theme-updated](https://github.com/Harshil-Anuwadia/wintux-dualboot-grub-theme-updated) @ 525dc38 | Copyright (c) 2025 Harshil Anuwadia |

The GRUB theme is the upstream build output for 1920x1080 (upstream
`build.sh 1920x1080 1`), copied unchanged. It converts the Cousine font
(Apache-2.0, Steve Matteson) and the Terminus (TTF) font (OFL-1.1, Dimitar
Toshkov Zhekov and Tilman Blumenbach) and embeds the "WinTux Dualboot"
artwork by ABOhiccups. The license texts are kept next to the theme, under
`system/grub/themes/win-tux-dualboot-fullscreen/licenses/`: the upstream MIT
license and asset credits in `system/grub/themes/win-tux-dualboot-fullscreen/licenses/wintux/`,
the Cousine Apache-2.0 license in `system/grub/themes/win-tux-dualboot-fullscreen/licenses/cousine/`
and the Terminus OFL-1.1 license in `system/grub/themes/win-tux-dualboot-fullscreen/licenses/terminus/`.
That directory is not installed to the system.

MIT License

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## GPL-3.0

- `modules/kitty/home/.config/kitty/kitty.conf` is adapted from the kitty
  example configuration: [kovidgoyal/kitty](https://github.com/kovidgoyal/kitty),
  GPL-3.0. Upstream commit: unknown — kitty ships no standalone example
  config; the defaults are embedded in its sources. The full license is in
  the upstream repository.

## Apache-2.0

- `modules/apps/home/.config/btop/btop.conf.in` is adapted from the btop
  default configuration: [aristocratos/btop](https://github.com/aristocratos/btop),
  Apache-2.0. The file declares btop v.1.4.7; upstream commit: unknown —
  btop ships no standalone config file (the defaults live in
  src/btop_config.cpp). The full license is in the upstream repository.

## BSD-3-Clause

- `system/unbound/pi-hole.conf` is adapted from the Unbound example
  configuration: [NLnetLabs/unbound](https://github.com/NLnetLabs/unbound),
  BSD-3-Clause. The full license is in the upstream repository.

- `modules/split-monitor-workspaces/plugin/` is vendored from
  [zjeffer/split-monitor-workspaces](https://github.com/zjeffer/split-monitor-workspaces),
  BSD-3-Clause, Copyright (c) 2022-2023, vaxerski. The license text is
  kept in the plugin directory.

## EUPL-1.2

- `system/pihole/dotfiles-dnsmasq.conf` and `system/pihole/pihole.toml.example`
  are adapted from Pi-hole configuration examples:
  [pi-hole/pi-hole](https://github.com/pi-hole/pi-hole), EUPL-1.2. The full
  license is in the upstream repository.
