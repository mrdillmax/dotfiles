# shellcheck shell=bash disable=SC2034
# Monitor layout template for laptops. install.sh rewrites this file after
# detecting the built-in panel and any external outputs.
#
# Example (single 2880x1800 panel at 200% scale):
#   MON_COUNT=1
#   MON_NAME=("eDP-1")
#   MON_MODE=("2880x1800@120")
#   MON_POSITION=("0x0")
#   MON_SCALE=("2")
#   MON_WS_FIRST=(1)
#   MON_WS_COUNT=(12)
#
# Ranges must not overlap and their counts must add up to at most 12
# (the bindable keys); an invalid layout falls back to the automatic
# split when rendered.

MON_COUNT=1
MON_NAME=("eDP-1")
MON_MODE=("preferred")
MON_POSITION=("0x0")
MON_SCALE=("1")
MON_WS_FIRST=(1)
MON_WS_COUNT=(12)

# App workspaces follow the monitor count: 8/9 with a second monitor,
# 6/7 on a single one (computed by install.sh).
