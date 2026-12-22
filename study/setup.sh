#!/usr/bin/env bash
# Connect this checkout to a local Markdown vault. Preserve existing files.
set -eu
umask 077
study=$(dirname "$(realpath -e -- "$0")")
vault=$(realpath -e -- "${1:?Pass an existing vault directory}")
[[ -d "$vault" ]] || { echo "Expected a directory" >&2; exit 1; }
config="$HOME/.config/asura-study/vault"
bin="$HOME/.local/bin/asura-study"
entry="$HOME/.local/share/applications/io.asura.Study.desktop"
icon="$HOME/.local/share/icons/hicolor/scalable/apps/io.asura.Study.svg"
if [[ -e "$config" || -L "$config" ]]; then
    [[ -f "$config" && "$(cat "$config")" == "$vault" ]] || {
        echo "Review $config before switching vaults." >&2; exit 1;
    }
fi
for file in "$bin" "$entry" "$icon"; do
    if [[ -e "$file" || -L "$file" ]]; then
        echo "Existing installation at $file. No files changed." >&2
        exit 1
    fi
done
/usr/bin/python3 -IB -c 'import gi, cairo; gi.require_version("Gtk", "4.0"); from gi.repository import Gtk'
mkdir -p "$(dirname "$config")" "$(dirname "$bin")" "$(dirname "$entry")" "$(dirname "$icon")" "$vault/projects"
if [[ ! -e "$config" ]]; then
    (set -C; printf '%s\n' "$vault" > "$config")
fi
note="$vault/projects/asura-study.md"
if [[ ! -e "$note" && ! -L "$note" ]]; then
    (set -C; cat "$study/examples/asura-study.md" > "$note")
fi
ln -sT "$study/asura-study" "$bin"
ln -sT "$study/io.asura.Study.desktop" "$entry"
ln -sT "$study/../plugins/asura.bar/shell/study.svg" "$icon"
echo "Asura Study installed. Launch with $bin"
