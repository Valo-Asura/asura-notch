"""List one directory for the wallpaper carousel. No recursion or image decoding."""
import json
import os
import sys
from pathlib import Path

EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp", ".bmp", ".avif"}


def contents(folder):
    items = []
    with os.scandir(folder) as entries:
        for entry in entries:
            if entry.name.startswith("."):
                continue
            try:
                directory = entry.is_dir()
                if not directory and (Path(entry.name).suffix.lower() not in EXTENSIONS or not entry.is_file()):
                    continue
                if os.access(entry.path, os.R_OK | (os.X_OK if directory else 0)):
                    items.append([entry.name, directory])
            except OSError:
                continue
    items.sort(key=lambda item: (not item[1], item[0].casefold()))
    return items


def listing(requested, saved, state):
    collection = state / "omarchy/current/theme/backgrounds"
    # Before the first saved choice, start at Omarchy's current background.
    if not requested and not saved:
        active = state / "omarchy/current/background"
        if active.is_symlink():
            saved = os.path.realpath(active)
    folder = Path(requested) if requested else (Path(saved).parent if saved else collection)
    try:
        items = contents(folder)
    except OSError:
        if requested:
            return {"error": "Folder unavailable"}
        folder = collection
        try:
            items = contents(folder)
        except OSError:
            items = []
    selected = next((i for i, item in enumerate(items) if not item[1] and str(folder / item[0]) == saved), 0)
    return {"folder": str(folder), "items": items, "selected": selected}


if __name__ == "__main__":
    print(json.dumps(listing(sys.argv[1], sys.argv[2], Path(sys.argv[3]))))
