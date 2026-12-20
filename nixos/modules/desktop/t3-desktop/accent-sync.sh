state="${XDG_STATE_HOME:-$HOME/.local/state}/t3os"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/t3os"
hex=$(cat "$state/accent" 2>/dev/null || true)
printf '%s' "$hex" | grep -qxE '#[0-9a-fA-F]{6}' || hex="$T3OS_NIX_ACCENT"
mkdir -p "$cache"

if [ -r "$HOME/.config/starship.toml" ]; then
  sed -E "s|^accent = \"#[0-9a-fA-F]{6}\"|accent = \"$hex\"|" "$HOME/.config/starship.toml" > "$cache/starship.toml.tmp"
  mv "$cache/starship.toml.tmp" "$cache/starship.toml"
fi

themes="${XDG_DATA_HOME:-$HOME/.local/share}/vicinae/themes"
mkdir -p "$themes"
if true; then
  id=t3os
  cat > "$themes/$id.toml.tmp" <<TOML
[meta]
name = "$id"
description = "t3os with the live accent"
variant = "dark"
inherits = "vicinae-dark"

[colors.core]
accent = "$hex"
accent_foreground = "#000000"
background = "#000000"
foreground = "#e6e1cf"
secondary_background = "#0c0c0c"
border = "#000000"

[colors.main_window]
border = "$hex"
footer = { background = "#000000" }

[colors.settings_window]
border = "$hex"

[colors.shortcut]
border = "#262626"

[colors.text]
muted = "#8a8a8a"
placeholder = "#5c5c5c"
selection = { background = "$hex", foreground = "#000000" }

[colors.text.links]
default = "$hex"

[colors.input]
border = "#262626"
border_focus = "$hex"

[colors.button.primary]
background = "#0c0c0c"
foreground = "#e6e1cf"
focus = { outline = "$hex" }

[colors.list.item.hover]
background = "#141414"
foreground = "#e6e1cf"
secondary_foreground = "#e6e1cf"

[colors.list.item.selection]
background = "$hex"
foreground = "#000000"
secondary_background = "$hex"
secondary_foreground = "#000000"

[colors.grid.item]
background = "#0c0c0c"
hover = { outline = "#8a8a8a" }
selection = { outline = "$hex" }

[colors.scrollbars]
background = "#262626"

[colors.loading]
bar = "$hex"
spinner = "$hex"
TOML
  mv "$themes/$id.toml.tmp" "$themes/$id.toml"
  rm -f "$themes/t3os-a.toml" "$themes/t3os-b.toml"
  if vicinae ping >/dev/null 2>&1; then
    systemctl --user try-restart vicinae.service >/dev/null 2>&1 || true
  fi
fi

t3cron emit t3os/theme/changed --source t3os-accent --data "{\"accent\":\"$hex\"}" >/dev/null 2>&1 || true
