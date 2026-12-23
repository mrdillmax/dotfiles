# Waybar: media control (music player control)

Add media player controls to Waybar via the built-in `mpris` module: an
icon-only status pill with click actions left = play/pause, middle =
previous, right = next. The module follows the active player through
playerctld, which the playerctl package D-Bus-activates on first use (waybar
already hard-depends on playerctl). Volume via scroll is deferred: the
built-in module has no on-scroll handling (interview Q4, user decision).

## Plan

Round 1 (committed `872e187`): built-in `mpris` pill, icon-only, before
`group/zvuk`, built-in click actions.

Round 2 — appearance fix (user: works, but the default tooltip stretches
across the screen; design confirmed: compact one-line tooltip, pill stays
icon-only):

- [ ] `modules/waybar/home/.config/waybar/config.jsonc`: mpris gets
      `"tooltip-format": "{dynamic}"`, `"title-len": 40`, `"dynamic-len": 64`
      and `"enable-tooltip-len-limits": true`; comment explains why the
      tooltip ignores length limits by default (verified in the 0.16.0
      source). Comments on their own lines.
- [ ] `tests/waybar-monitor.sh`: assert the four tooltip options in the
      existing mpris jq chain.
- [ ] No `style.css` change: the icon-only pill style stays.

---
date: 2026-12-09
commit: `c1eddea`
files: `modules/waybar/home/.config/waybar/config.jsonc tests/waybar-monitor.sh`
check: 1. Після ./install.sh і перезапуску бару: наведення на медіа-пігулку показує компактний тултип «Назва… — Артист [00:04/13:20]» (максимум ~64 символи), а не рядок на всю ширину екрана.
  2. На довшому треку/відео (напр. Firefox з довгою назвою): назва обрізається «…», час компактний (00:04/13:20, не 00:00:04/13:20).
  3. Пігулка не змінилася: лише іконка стану; лівий/середній/правий кліки працюють як раніше.
done: Медіа-пігулка mpris: іконка стану з кліками play/pause, prev, next; компактний тултип {dynamic} з лімітами довжини (title-len 40, dynamic-len 64, enable-tooltip-len-limits) — перевірено юзером на живій машині.
notes: очікує інтерв'ю r1: механізм (built-in mpris vs custom+playerctl), розташування, вміст/дія кнопки right, джерело гучності (wpctl vs playerctl volume).
  рішення: scroll=volume відкладено (рішення юзера Q4) — вбудований mpris не підтримує on-scroll; можливе майбутнє розширення через custom-модуль.
  реалізація: config.jsonc (mpris перед group/zvuk, формат {status_icon} + status-icons, tooltip), style.css (#mpris у секцію standalone pills + hover), tests/waybar-monitor.sh (нова jq-перевірка + #mpris у style-grep). make lint ok; tests/run.sh 42 файли, 600 passed 0 failed; mutation-перевірка: зламаный format → 1 red, відновлено → green.
  фінальний стан: коміт 872e187; make lint ok; tests/run.sh 42 файли, 600 passed 0 failed.
  жива перевірка: модуль працює (firefox paused, тултип з'являється), але вигляд не влаштовує юзера — занадто широкий дефолтний тултип без обрізання. Запит: пошукати в неті, як оформлюють mpris у інших, і виправити вигляд.
  дослідження вигляду ( waybar 0.16.0 source + wiki + HyDE/alexforsale dotfiles): причина широкого тултипа — дефолт tooltip-len-limits=false, тултип ігнорує всі ліміти довжини (title-len/dynamic-len дефолт -1); час у тултипі повний 00:00:04/00:13:20 через 'keep position format same as length'; тултип рендериться як Pango markup (метадані escape-яться, отже markup у tooltip-format безпечний); on-scroll у mpris немає (on-scroll у HyDE — мертвий конфиг). Спільнота: HyDE — багаторядковий тултип (title/artist/час/player+hints) + max-length на барі; wiki/alexforsale — {player_icon} {dynamic} на барі, italic на паузі. Запропоновано юзеру: A (рек.) компактний однорядковий тултип {dynamic} + title-len 40 + dynamic-len 64 + enable-tooltip-len-limits true (час стає 00:04/13:20); B багаторядковий title/час/Player; C дефолтний формат + ліміти. Друге рішення: пігулка лишається icon-only чи додавати обрізаний трек.
  рішення юзера: тултип A (компактний {dynamic} + ліміти), пігулка лишається icon-only. реалізовано: config.jsonc (tooltip-format {dynamic}, title-len 40, dynamic-len 64, enable-tooltip-len-limits true + коментар-пояснення), tests (4 нові jq-перевірки). waybar-monitor.sh 19/19; mutation: title-len 41 → 1 red, відновлено → green.
