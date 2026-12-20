event() {
  t3cron emit project/3it/vpn/state --source vpn3it-mutex --data "$1" >/dev/null 2>&1
}
held() { ip link show tun0 >/dev/null 2>&1 && pgrep -x openconnect >/dev/null; }
active() { systemctl --user is-active -q "$1"; }

released="${XDG_RUNTIME_DIR:-/tmp}/vpn3it-released"
listener=""
if [ "$VPN3IT_PRIORITY" != 1 ]; then
  mosquitto_sub -h 127.0.0.1 -q 1 -t project/3it/vpn/release | while IFS= read -r msg; do
    held || continue
    who=$(jq -r '.data.host // empty' <<<"$msg" 2>/dev/null || true)
    who=${who:-another host}
    printf '%s\n' "$who" >"$released"
    event "$(jq -nc --arg who "$who" '{state: "released", who: $who}')" || true
    /run/wrappers/bin/sudo "$(command -v pkill)" -SIGINT openconnect || true
  done &
  listener=$!
fi

last=$(mosquitto_sub -h 127.0.0.1 -t project/3it/vpn/state --retained-only -C 1 -W 1 2>/dev/null | jq -c '.data | {state, through}' 2>/dev/null || true)
while true; do
  if [ -n "$listener" ] && ! kill -0 "$listener" 2>/dev/null; then
    echo "release listener died" >&2
    exit 1
  fi
  through=""
  active doubletunnel && through=andamp
  if held; then
    state=held
  elif active vpn3it || active doubletunnel; then
    state=connecting
  else
    state=free
    through=""
  fi
  now=$(jq -nc --arg s "$state" --arg t "$through" '{state: $s, through: (if $t == "" then null else $t end)}')
  if [ "$now" != "$last" ]; then
    if event "$(jq -c 'with_entries(select(.value != null))' <<<"$now")"; then
      last=$now
    fi
  fi
  sleep 2
done
