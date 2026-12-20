template="${T3OS_HERDR_TEMPLATE:-$HERDR_TEMPLATE}"
dir="${XDG_CONFIG_HOME:-$HOME/.config}/herdr"
if [ -n "$T3OS_PALETTE" ]; then
  palette=$("$T3OS_PALETTE")
else
  palette=$(cat "$HERDR_FALLBACK_PALETTE")
fi
script=$(jq -r --arg shell "$HERDR_SHELL" --arg resume "$HERDR_RESUME_AGENTS" '. + {shell: $shell, resume_agents: $resume} | to_entries[] | "s|@\(.key)@|\(.value)|g"' <<<"$palette")
mkdir -p "$dir"
sed "$script" "$template" > "$dir/config.toml.tmp"
mv -f "$dir/config.toml.tmp" "$dir/config.toml"
if [ -S "$dir/herdr.sock" ]; then
  herdr server reload-config || true
fi
