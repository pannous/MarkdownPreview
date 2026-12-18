#!/bin/bash
# Quitting keeps the open files for the next launch: open two files hidden, quit, relaunch with none, see which it opened.
# Skipped while the app is already running, so it never quits the user's session.
set -uo pipefail
PROBES="$(cd "$(dirname "$0")" && pwd)"
APP=/Applications/MarkdownPreview.app
BUNDLE_ID=com.pannous.MarkdownPreview
SETTLE_SECONDS=4
EXPECTED="other.md sample.md "

held_files() { lsof -p "$(pgrep -f "$APP/Contents/MacOS")" 2>/dev/null | grep -oE '[a-z]+\.md$' | sort -u | tr '\n' ' '; }
quit_app() { osascript -e "tell application id \"$BUNDLE_ID\" to quit"; sleep "$SETTLE_SECONDS"; }

if pgrep -qf "$APP/Contents/MacOS"; then echo "skip restore_tabs: the app is running"; exit 0; fi
open -g -j -a "$APP" "$PROBES/sample.md" "$PROBES/other.md"; sleep "$SETTLE_SECONDS"
quit_app
open -g -j -a "$APP"; sleep "$SETTLE_SECONDS"
restored="$(held_files)"
quit_app
if [ "$restored" = "$EXPECTED" ]; then echo "ok   quit keeps the tabs for the next launch"; else echo "FAIL quit keeps the tabs (relaunch opened: '$restored')"; exit 1; fi
