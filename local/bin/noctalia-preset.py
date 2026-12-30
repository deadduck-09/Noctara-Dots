#!/usr/bin/env python3
"""Save and switch Noctalia layouts. Plugin settings never go into presets.

  noctalia-preset.py save NAME   store the current settings as NAME
  noctalia-preset.py menu        pick a preset in the launcher
  noctalia-preset.py             switch to the next preset (sorted by name)
"""
import fcntl, json, os, re, shutil, subprocess, sys, tomllib
from pathlib import Path

home = Path.home()
v5 = shutil.which("noctalia") is not None
if v5:
    state = Path(os.environ.get("XDG_STATE_HOME") or home / ".local/state")
    live = state / "noctalia/settings.toml"
else:
    live = home / ".config/noctalia/settings.json"

store = home / ".config/noctalia-presets"
store.mkdir(parents=True, exist_ok=True)
current = store / "current"

HEADER = re.compile(r"""^\s*\[\[?\s*([\w\-."'/ ]+?)\s*\]\]?\s*(#.*)?$""")
PRIVATE = ("plugins", "plugin_settings")  # always stay as they are now


def split(text):
    """Return (layout, plugin data) as two strings."""
    if not v5:
        data = json.loads(text)
        private = {k: data.pop(k) for k in PRIVATE if k in data}
        return json.dumps(data, indent=2), json.dumps(private)
    parts, private = ([], []), False
    for line in text.splitlines(keepends=True):
        header = HEADER.match(line)
        if header:
            private = header[1].split(".")[0].strip("\"' ") in PRIVATE
        parts[private].append(line if line.endswith("\n") else line + "\n")
    return "".join(parts[0]), "".join(parts[1])


def write(path, text):
    """Replace a file in one step, so Noctalia never reads half of it."""
    (tomllib if v5 else json).loads(text)  # refuse to write a broken file
    path = path.resolve()  # keep symlinks intact
    tmp = path.with_name(path.name + ".tmp")
    tmp.write_text(text)
    os.replace(tmp, path)


def merge(layout, private):
    if not v5:
        return json.dumps({**json.loads(layout), **json.loads(private)}, indent=2)
    return layout + private


args = sys.argv[1:]
if not (args in ([], ["menu"]) or len(args) == 2 and args[0] == "save"):
    sys.exit(__doc__)

lock = open(store / ".lock", "w")
try:  # ignore a second key press while one is still running
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except BlockingIOError:
    sys.exit()

# Remove plugin data that older versions of this script copied
for old in store.glob(f"*{live.suffix}"):
    write(old, split(old.read_text())[0])

if args[:1] == ["save"]:
    name = args[1]
    if name == "backup":
        sys.exit('"backup" is reserved, use another name')
    write(store / f"{name}{live.suffix}", split(live.read_text())[0])
    current.write_text(name)
    print("saved", name)
    sys.exit()

names = sorted(p.stem for p in store.glob(f"*{live.suffix}") if p.stem != "backup")
if not names:
    sys.exit("No presets yet. Run: noctalia-preset.py save 1-left")
last = current.read_text() if current.exists() else ""
if args == ["menu"]:
    picker = ["noctalia", "dmenu"] if v5 else ["noctalia-dmenu"]
    pick = subprocess.run(picker + ["-p", "Pick a layout"], input="\n".join(names),
                          capture_output=True, text=True)
    new = pick.stdout.strip()
    if new not in names:  # Escape, or typed something else
        sys.exit()
else:
    new = names[(names.index(last) + 1) % len(names)] if last in names else names[0]

layout, private = split(live.read_text())
write(store / f"backup{live.suffix}", layout)
write(live, merge((store / f"{new}{live.suffix}").read_text(), private))
current.write_text(new)
if shutil.which("notify-send"):
    subprocess.run(["notify-send", "-a", "Noctalia", "Layout changed", new])
