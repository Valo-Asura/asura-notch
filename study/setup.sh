#!/usr/bin/env bash
# Connect this checkout to a local Markdown vault. Preserve existing files.
set -eu
# Create all new files/directories with owner-only permissions by default.
umask 077
# Resolve this script's directory and the target vault directory canonically.
study=$(dirname "$(realpath -e -- "$0")")
vault=$(realpath -e -- "${1:?Pass an existing vault directory}")
[[ -d "$vault" ]] || { echo "Expected a directory" >&2; exit 1; }
[[ -O "$vault" ]] || { echo "Vault is not owned by the current user: $vault" >&2; exit 1; }

# Reject symlinked projects/ or note files so setup cannot write outside the vault.
projects="$vault/projects"
note="$projects/asura-study.md"
if [[ -L "$projects" ]]; then
    echo "Refusing symlinked vault projects directory: $projects" >&2
    exit 1
fi
if [[ -L "$note" ]]; then
    echo "Refusing symlinked study note: $note" >&2
    exit 1
fi
if [[ -e "$projects" ]] && [[ -d "$projects" ]]; then
    canonical_projects=$(realpath -e -- "$projects")
    [[ "$canonical_projects" == "$vault"/* ]] || {
        echo "Vault projects directory resolves outside the vault: $projects" >&2
        exit 1
    }
fi

# Destination paths for the vault config, launcher, desktop entry, and app icon.
config="$HOME/.config/asura-study/vault"
bin="$HOME/.local/bin/asura-study"
entry="$HOME/.local/share/applications/io.asura.Study.desktop"
icon="$HOME/.local/share/icons/hicolor/scalable/apps/io.asura.Study.svg"

# Refuse to silently switch an already-configured vault.
if [[ -e "$config" || -L "$config" ]]; then
    [[ -f "$config" && "$(cat "$config")" == "$vault" ]] || {
        echo "Review $config before switching vaults." >&2; exit 1;
    }
fi
# Stop before making changes if any launcher/entry/icon path already exists.
for file in "$bin" "$entry" "$icon"; do
    if [[ -e "$file" || -L "$file" ]]; then
        echo "Existing installation at $file. No files changed." >&2
        exit 1
    fi
done

# Verify required system packages (PyGObject, Pycairo, GTK 4) before writing anything.
/usr/bin/python3 -IB -c 'import gi, cairo; gi.require_version("Gtk", "4.0"); from gi.repository import Gtk'

# Create parent folders and re-verify <vault>/projects resolves strictly inside $vault.
mkdir -p "$(dirname "$config")" "$(dirname "$bin")" "$(dirname "$entry")" "$(dirname "$icon")"
mkdir -p "$vault/projects"
canonical_projects=$(realpath -e -- "$vault/projects")
[[ "$canonical_projects" == "$vault"/* ]] || {
    echo "Vault projects directory resolves outside the vault: $vault/projects" >&2
    exit 1
}
if [[ -L "$vault/projects/asura-study.md" ]]; then
    echo "Refusing symlinked study note: $vault/projects/asura-study.md" >&2
    exit 1
fi

# Noclobber (set -C) writes: create vault pointer and starter note only if missing.
if [[ ! -e "$config" ]]; then
    (set -C; printf '%s\n' "$vault" > "$config")
fi
note="$vault/projects/asura-study.md"
if [[ ! -e "$note" && ! -L "$note" ]]; then
    (set -C; cat "$study/examples/asura-study.md" > "$note")
fi

# Symlink launcher, desktop entry, and icon back to this checkout.
ln -sT "$study/asura-study" "$bin"
ln -sT "$study/io.asura.Study.desktop" "$entry"
ln -sT "$study/../plugins/asura.bar/shell/study.svg" "$icon"
echo "Asura Study installed. Launch with $bin"
