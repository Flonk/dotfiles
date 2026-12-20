cmd="${1:-status}"
[ $# -gt 0 ] && shift

ipc() {
  out=$(qs ipc call bar "$@" 2>&1) || {
    echo "quickshell is not answering: $out" >&2
    exit 1
  }
  printf '%s\n' "$out"
}

dsp() {
  hyprctl dispatch "$1" >/dev/null
}

address() {
  hyprctl -j clients | jq -r --arg c "t3-stage-$1" 'first(.[] | select(.class == $c)) | .address // empty'
}

spawn() {
  case "$1" in
  chat) setsid -f foot --app-id t3-stage-chat t3os twitch chat >/dev/null 2>&1 </dev/null 9>&- ;;
  term) setsid -f foot --app-id t3-stage-term >/dev/null 2>&1 </dev/null 9>&- ;;
  esac
  for _ in $(seq 50); do
    a=$(address "$1")
    [ -n "$a" ] && { echo "$a"; return 0; }
    sleep 0.1
  done
  return 1
}

show() {
  local tab=$1 x=$2 y=$3 w=$4 h=$5 a ws sel
  a=$(address "$tab")
  [ -n "$a" ] || a=$(spawn "$tab") || {
    echo "could not open the $tab terminal" >&2
    return 1
  }
  sel="address:$a"
  ws=$(hyprctl -j monitors | jq -r --argjson x "$x" --argjson y "$y" 'first(.[] | select(.x <= $x and .y <= $y and $x < .x + (.width / .scale) and $y < .y + (.height / .scale))) | .activeWorkspace.id')
  if [ "$(hyprctl -j clients | jq -r --arg a "$a" 'first(.[] | select(.address == $a)) | .pinned')" != true ]; then
    dsp "hl.dsp.window.move({ workspace = $ws, window = \"$sel\", follow = false })"
    dsp "hl.dsp.window.pin({ action = \"enable\", window = \"$sel\" })"
  fi
  dsp "hl.dsp.window.resize({ x = $w, y = $h, window = \"$sel\" })"
  dsp "hl.dsp.window.move({ x = $x, y = $y, window = \"$sel\" })"
}

hide() {
  local a
  a=$(address "$1")
  [ -n "$a" ] || return 0
  dsp "hl.dsp.window.pin({ action = \"disable\", window = \"address:$a\" })"
  dsp "hl.dsp.window.move({ workspace = \"special:t3stage\", window = \"address:$a\", follow = false })"
}

close() {
  local a
  a=$(address "$1")
  [ -n "$a" ] || return 0
  dsp "hl.dsp.window.close({ window = \"address:$a\" })"
}

case "$cmd" in
mode)
  m="${1:-}"
  if [ -z "$m" ]; then
    ipc status | jq -r '"\(.mode) (\(.bar) bar)"'
    exit 0
  fi
  case "$m" in
  auto | normal | twitch | toggle) ipc mode "$m" | jq -r '"\(.mode) (\(.bar) bar)"' ;;
  *)
    echo "usage: t3os settings bar mode [auto|normal|twitch|toggle]" >&2
    exit 2
    ;;
  esac
  ;;
tab)
  case "${1:-}" in
  chat | term | mixer) ipc tab "$1" | jq -r .tab ;;
  *)
    echo "usage: t3os settings bar tab chat|term|mixer" >&2
    exit 2
    ;;
  esac
  ;;
status)
  ipc status | jq .
  ;;
_place)
  exec 9>"${XDG_RUNTIME_DIR:-/tmp}/t3os-bar-place.lock"
  flock 9
  tab="${1:-none}"
  if [ "$tab" = off ]; then
    close chat
    close term
    exit 0
  fi
  for t in chat term; do
    if [ "$t" = "$tab" ]; then
      show "$t" "$2" "$3" "$4" "$5"
    else
      hide "$t"
    fi
  done
  ;;
*)
  echo "usage: t3os settings bar mode|tab|status" >&2
  exit 2
  ;;
esac
