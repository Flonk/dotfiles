import json
import os
import pathlib
import re
import subprocess
import sys
import tempfile

target = sys.argv[1]
accent = json.load(sys.stdin)["accent"]
base = os.environ["T3OS_SCHEME_BASE"]
built = os.environ["T3OS_SCHEME_NIX"]
bake = os.environ["T3OS_BAKE"]
home = pathlib.Path.home()
config = pathlib.Path(os.environ.get("XDG_CONFIG_HOME") or home / ".config")
hexes = re.compile(r"#([0-9a-fA-F]{6})")


def palette(path):
    text = open(path).read()
    return {k: v.lower() for k, v in re.findall(r"(base0[0-9A-F]):\s*\"?#?([0-9a-fA-F]{6})", text)}


with tempfile.TemporaryDirectory() as tmp:
    out = os.path.join(tmp, "scheme.yaml")
    subprocess.run([sys.executable, "-I", bake, "scheme", base, accent, out], check=True)
    live = palette(out)
old = palette(built)
swap = {old[k]: live[k] for k in old if k in live}


def recolour(text):
    return hexes.sub(lambda m: "#" + swap.get(m.group(1).lower(), m.group(1)), text)


def write(path, data):
    path.parent.mkdir(parents=True, exist_ok=True)
    part = path.with_name(path.name + ".tmp")
    part.write_text(json.dumps(data, indent=2))
    part.replace(path)


zed = config / "zed/themes/stylix.json"
if target == "zed" and zed.exists():
    theme = json.loads(recolour(zed.read_text()))
    theme["name"] = "T3OS"
    for variant in theme.get("themes", []):
        variant["name"] = "T3OS"
    write(config / "zed/themes/t3os.json", theme)

extensions = home / ".vscode/extensions"
code = extensions / "stylix.stylix/themes/stylix.json"
if target == "vscode" and code.exists():
    ext = extensions / "t3os.t3os-theme"
    theme = json.loads(recolour(code.read_text()))
    theme["name"] = "T3OS"
    write(ext / "themes/t3os.json", theme)
    write(ext / "package.json", {
        "name": "t3os-theme",
        "publisher": "t3os",
        "displayName": "T3OS",
        "version": "0.0.1",
        "engines": {"vscode": "*"},
        "categories": ["Themes"],
        "contributes": {"themes": [{"label": "T3OS", "uiTheme": "vs-dark", "path": "./themes/t3os.json"}]},
    })
    registry = extensions / "extensions.json"
    entries = json.loads(registry.read_text()) if registry.exists() else []
    if not any(e.get("identifier", {}).get("id") == "t3os.t3os-theme" for e in entries):
        entries.append({
            "identifier": {"id": "t3os.t3os-theme"},
            "version": "0.0.1",
            "location": {"$mid": 1, "path": str(ext), "scheme": "file"},
            "relativeLocation": "t3os.t3os-theme",
        })
        write(registry, entries)
