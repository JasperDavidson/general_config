#!/bin/bash
set -euo pipefail

shopt -s nullglob
wallpapers=("$HOME"/wallpapers/*.{jpg,jpeg,png})

if ((${#wallpapers[@]} == 0)); then
	echo "No wallpapers found in $HOME/wallpapers" >&2
	exit 1
fi

current=$(/usr/bin/osascript -e 'tell application "System Events" to get picture of first desktop')
candidates=()
for wallpaper in "${wallpapers[@]}"; do
	if [[ "$wallpaper" != "$current" ]]; then
		candidates+=("$wallpaper")
	fi
done

if ((${#candidates[@]} == 0)); then
	candidates=("${wallpapers[@]}")
fi

wall=$(/opt/homebrew/bin/gshuf -n 1 -e "${candidates[@]}")

/usr/bin/osascript - "$wall" <<'APPLESCRIPT'
on run argv
	tell application "System Events"
		set picture of every desktop to item 1 of argv
	end tell
end run
APPLESCRIPT

printf 'Set wallpaper: %s\n' "$wall"
