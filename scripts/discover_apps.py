
import os
import json
import shlex
import shutil
from pathlib import Path

home = Path.home()

roots = [
    Path(os.environ.get("XDG_DATA_HOME") or home / ".local/share")
]

roots.extend(
    Path(p) for p in
    (os.environ.get("XDG_DATA_DIRS") or
     "/usr/local/share:/usr/share").split(":")
    if p
)

roots.extend([
    home / ".local/share/flatpak/exports/share",
    Path("/var/lib/flatpak/exports/share"),
])

chromium = {
    "brave", "brave-browser", "chromium",
    "chrome", "google-chrome", "vivaldi",
    "msedge", "microsoft-edge", "opera",
}

electron = {
    "discord", "vesktop", "chatgpt",
    "slack", "obsidian", "code",
    "visual-studio-code", "signal-desktop",
    "element-desktop",
}

seen = set()
apps = []

def read_entry(path):
    values = {}
    active = False

    for line in path.read_text(
        encoding="utf-8", errors="replace"
    ).splitlines():
        line = line.strip()

        if line.startswith("["):
            active = line == "[Desktop Entry]"
            continue

        if active and "=" in line and not line.startswith("#"):
            key, value = line.split("=", 1)
            values[key] = value

    return values

def classify(entry_id, cls, executable):
    identifiers = {
        entry_id.lower(),
        cls.lower(),
        Path(executable).name.lower(),
    }

    if identifiers & chromium:
        return "Chromium", "Known browser"

    if identifiers & electron:
        return "Electron", "Known application"

    resolved = shutil.which(executable)

    if resolved:
        path = Path(resolved).resolve()
        directory = path.parent

        if path.name.startswith("electron"):
            return "Electron", "Runtime executable"

        for resource in (
            "resources/app.asar",
            "resources/app/package.json",
            "resources/electron.asar",
        ):
            if (directory / resource).is_file():
                return "Electron", "Runtime resources"

        if (
            (directory / "resources.pak").is_file()
            and (directory / "icudtl.dat").is_file()
        ):
            return "Unknown Chromium-based", "Runtime resources"

    return "Unknown", "Requires runtime confirmation"

for root in dict.fromkeys(roots):
    directory = root / "applications"

    if not directory.is_dir():
        continue

    for path in sorted(directory.rglob("*.desktop")):
        entry_id = str(
            path.relative_to(directory)
        ).replace("/", "-").removesuffix(".desktop")

        if entry_id in seen:
            continue

        seen.add(entry_id)

        try:
            data = read_entry(path)

            if data.get("Type") != "Application":
                continue

            if data.get("Hidden", "").lower() == "true":
                continue

            if data.get("NoDisplay", "").lower() == "true":
                continue

            args = shlex.split(data.get("Exec", ""))

            if not args:
                continue

            executable = args[0]
            cls = data.get("StartupWMClass") or entry_id

            runtime, evidence = classify(
                entry_id, cls, executable
            )

            apps.append({
                "id": entry_id,
                "name": data.get("Name", entry_id),
                "class": cls,
                "classVerified": False,
                "icon": data.get("Icon", ""),
                "runtime": runtime,
                "evidence": evidence,
                "desktopFile": str(path),
                "running": False,
                "windows": 0,
            })

        except (OSError, ValueError):
            continue

apps.sort(key=lambda app: app["name"].lower())

print(json.dumps(apps))

