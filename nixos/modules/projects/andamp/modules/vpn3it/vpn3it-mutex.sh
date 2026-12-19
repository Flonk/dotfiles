pub() { mosquitto_pub -h 127.0.0.1 -q 1 "$@" 2>/dev/null; }
event() {
  t3cron emit mutex/vpn3it/event --source vpn3it-mutex --data "$(jq -nc --arg state "$1" --arg who "${2:-}" '{state: $state} + (if $who != "" then {who: $who} else {} end)')" >/dev/null 2>&1 || true
}
held() { ip link show tun0 >/dev/null 2>&1 && pgrep -x openconnect >/dev/null; }

released="${XDG_RUNTIME_DIR:-/tmp}/vpn3it-released"
listener=""
if [ "$VPN3IT_PRIORITY" != 1 ]; then
  mosquitto_sub -h 127.0.0.1 -q 1 -t mutex/vpn3it/release | while IFS= read -r who; do
    held || continue
    who=${who:-another host}
    printf '%s\n' "$who" >"$released"
    event released "$who"
    /run/wrappers/bin/sudo "$(command -v pkill)" -SIGINT openconnect || true
  done &
  listener=$!
fi

last=""
while true; do
  if [ -n "$listener" ] && ! kill -0 "$listener" 2>/dev/null; then
    echo "release listener died" >&2
    exit 1
  fi
  if held; then state=held; else state=free; fi
  if [ "$state" != "$last" ]; then
    if pub -r -t mutex/vpn3it/state -m "$state"; then
      [ -n "$last" ] && event "$state"
      last=$state
    fi
  fi
  sleep 2
done
