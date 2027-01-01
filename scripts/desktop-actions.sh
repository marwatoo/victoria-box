#!/bin/sh
# desktop-actions.sh newfolder <name> | newfile <name> | emptytrash      (the dialogs are cards/PromptCard.qml)
say() { notify-send -a victoria-box "Desktop" "$1" 2>/dev/null; echo "$1" >&2; }

create() {   # $1 = folder | file, $2 = name
    dir=$(xdg-user-dir DESKTOP 2>/dev/null)
    if [ -z "$dir" ] || [ "${dir%/}" = "${HOME%/}" ]; then dir="$HOME/Desktop"; fi
    mkdir -p "$dir" || exit 1
    case $2 in ""|.|..|*/*) say "Invalid name: $2"; exit 1 ;; esac
    path="$dir/$2"
    if [ -e "$path" ] || [ -L "$path" ]; then say "\"$2\" already exists"; exit 1; fi
    if [ "$1" = folder ]; then mkdir -- "$path"; else (set -C; : > "$path"); fi || say "Could not create \"$2\""
}

case $1 in
    newfolder)  create folder "$2" ;;
    newfile)    create file "$2" ;;
    emptytrash)
        if command -v gio >/dev/null 2>&1; then gio trash --empty
        else t="${XDG_DATA_HOME:-$HOME/.local/share}/Trash"; find "$t/files" "$t/info" -mindepth 1 -delete
        fi && say "Trash emptied" || say "Could not empty the trash" ;;
    *) echo "usage: $0 newfolder <name> | newfile <name> | emptytrash" >&2; exit 2 ;;
esac
