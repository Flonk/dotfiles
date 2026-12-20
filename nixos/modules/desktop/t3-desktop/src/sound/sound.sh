#!/usr/bin/env bash
set -euo pipefail

dir="${T3_SOUND_DIR:?}"
state="${XDG_STATE_HOME:-$HOME/.local/state}/t3-sound"
mkdir -p "$state"

usage() {
  echo "usage: t3os-sound play <name> | list | mute [on|off|toggle] | status | daemon" >&2
  exit 2
}

play() {
  [ -e "$state/muted" ] && return 0
  local f="$dir/$1.wav"
  [ -f "$f" ] || { echo "no sound: $1" >&2; return 1; }
  pw-play --media-role=Notification --volume="${T3_SOUND_VOLUME:-1}" "$f" >/dev/null 2>&1 &
}

daemon() {
  declare -A last=() prev=()
  fire() {
    local now
    now=$(date +%s%3N)
    (( now - ${last[$1]:-0} < 300 )) && return 0
    last[$1]=$now
    play "$1" || true
  }
  {
    while :; do
      mosquitto_sub -h 127.0.0.1 -R -F 'bus %t %p' -t '#' 2>/dev/null || true
      sleep 5
    done &
    udevadm monitor --udev --subsystem-match=usb/usb_device 2>/dev/null | while read -r src _ action _; do
      [ "$src" = UDEV ] && echo "udev $action"
    done &
    wait
  } | while read -r kind topic payload; do
    if [ "$kind" = udev ]; then
      case "$topic" in
        add) fire device-in ;;
        remove) fire device-out ;;
      esac
      continue
    fi
    case "$topic" in
      agent/*/state)
        name=${topic#agent/}
        name=${name%/state}
        before=${prev[$name]:-}
        payload=$(jq -r '.data.state // empty' <<<"$payload" 2>/dev/null || true)
        prev[$name]=$payload
        case "$payload" in
          waiting) fire attention ;;
          online) [[ $before == thinking || $before == heavy ]] && fire notification ;;
        esac
        continue
        ;;
      agent/*) continue ;;
      t3os/screen/shot)
        fire screenshot
        continue
        ;;
    esac
    level=$(printf '%s %s\n' "$topic" "$payload" | t3cron feed - 2>/dev/null | jq -r '.level // ""' 2>/dev/null || true)
    if [ "${level:-}" = error ]; then
      fire error
    elif [[ $topic == notify/* ]]; then
      fire notification
    fi
  done
}

case "${1:-}" in
  play)
    [ -n "${2:-}" ] || usage
    play "$2"
    wait
    ;;
  list)
    for f in "$dir"/*.wav; do basename "$f" .wav; done
    ;;
  mute)
    case "${2:-toggle}" in
      on) touch "$state/muted" ;;
      off) rm -f "$state/muted" ;;
      toggle) if [ -e "$state/muted" ]; then rm -f "$state/muted"; else touch "$state/muted"; fi ;;
      *) usage ;;
    esac
    [ -e "$state/muted" ] && echo muted || echo unmuted
    ;;
  status)
    [ -e "$state/muted" ] && echo muted || echo unmuted
    ;;
  daemon)
    daemon
    ;;
  *)
    usage
    ;;
esac
