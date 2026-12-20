import importlib.util
import json
import os
import pathlib
import re
import sys
import tempfile

spec = importlib.util.spec_from_file_location("bake", os.environ["T3OS_BAKE"])
bake = importlib.util.module_from_spec(spec)
spec.loader.exec_module(bake)

nix_accent = os.environ["T3OS_NIX_ACCENT"]
state = pathlib.Path(os.environ.get("XDG_STATE_HOME") or pathlib.Path.home() / ".local/state") / "t3os/accent"
accent = state.read_text().strip() if state.exists() else ""
if not re.fullmatch(r"#[0-9a-fA-F]{6}", accent):
    accent = nix_accent
accent = accent.lower()

base = os.environ["T3OS_SCHEME_BASE"]
if os.environ.get("T3OS_ACCENT_SCHEME") == "1":
    with tempfile.TemporaryDirectory() as tmp:
        out = os.path.join(tmp, "scheme.yaml")
        bake.accent_scheme(base, bake.parse(accent), out)
        text = open(out).read()
else:
    text = open(base).read()

palette = {k: "#" + v.lower() for k, v in re.findall(r"(base0[0-9A-F]):\s*\"?#?([0-9a-fA-F]{6})", text)}
palette["accent"] = accent
ground = os.environ.get("T3OS_GROUND", "")
palette["ground"] = ground if ground and accent == nix_accent.lower() else bake.to_hex(bake.derive_ground(bake.parse(accent)))
json.dump(palette, sys.stdout)
