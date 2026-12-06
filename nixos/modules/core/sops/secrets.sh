set -E
shopt -s inherit_errexit

repo="${T3OS_REPO:-$HOME/repos/personal/dotfiles}"
flake="$repo/nixos"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/t3os/secrets"
rot_root="$state_root/rotating"
log_root="$state_root/logs"
here="${T3_LOCAL_INSTALLATION:-}"
current=""
verbose=0
cmd="${1:-}"
[ $# -gt 0 ] && shift

if [ -t 1 ] || [ -n "${T3OS_COLOR:-}" ]; then
  hex="${T3_ACCENT:-#88c0d0}"
  hex="${hex#\#}"
  A=$(printf '\033[38;2;%d;%d;%dm' "0x${hex:0:2}" "0x${hex:2:2}" "0x${hex:4:2}")
  D=$'\033[2m' B=$'\033[1m' R=$'\033[0m' G=$'\033[32m' Y=$'\033[33m' E=$'\033[31m'
else
  A="" D="" B="" R="" G="" Y="" E=""
fi
live=0
[ -t 1 ] && live=1

usage() {
  cat >&2 <<'USAGE'
usage: t3os secrets list
       t3os secrets show NAME
       t3os secrets status
       t3os secrets rotate [NAME] [--dry-run] [-y] [-v]
USAGE
  exit 2
}

title() { printf '\n%s%s%s\n' "$B" "$1" "$R"; }
row() { printf '  %s%-10s%s %s\n' "$D" "$1" "$R" "$2"; }
note() { printf '      %s%s%s\n' "$D" "$1" "$R"; }
dur() { if (($1 >= 60)); then printf '%dm%02ds' $(($1 / 60)) $(($1 % 60)); else printf '%ds' "$1"; fi; }
fp() { sha256sum "$1" | cut -c1-8; }
short() { sed -E 's#/nix/store/[a-z0-9]{32}-##g; s/\x1b\[[0-9;]*m//g' | tr -d '\r' | cut -c1-"${1:-70}"; }

emit() {
  local topic=$1 level=$2 desc=$3
  shift 3
  command -v t3os >/dev/null 2>&1 && t3os bus emit "secrets/$topic" "$level" "$desc" "$@" >/dev/null 2>&1 || true
}

spin_wait() {
  local pid=$1 label=$2 log=$3 start=$SECONDS i=0 frames='⠋⠙⠹⠸⠼⠴⠦⠧⠇⠏' last
  while kill -0 "$pid" 2>/dev/null; do
    last=$(grep -v '^\s*$' "$log" 2>/dev/null | tail -n 1 | short 60 || true)
    printf '\r\033[K  %s%s%s %s %s%s  %s%s' "$A" "${frames:i++%10:1}" "$R" "$label" "$D" "$(dur $((SECONDS - start)))" "$last" "$R"
    sleep 0.15
  done
  printf '\r\033[K'
  wait "$pid"
}

task() {
  local label=$1 log start=$SECONDS rc=0 pid
  shift
  log=$(mktemp)
  "$@" >"$log" 2>&1 &
  pid=$!
  if [ "$verbose" = 1 ]; then
    printf '  %s›%s %s\n' "$A" "$R" "$label"
    tail -n +1 -f --pid="$pid" "$log" | short 200 | sed 's/^/      /'
    wait "$pid" || rc=$?
  elif [ "$live" = 1 ]; then
    spin_wait "$pid" "$label" "$log" || rc=$?
  else
    wait "$pid" || rc=$?
  fi
  { printf '\n=== %s (exit %s, %ss)\n' "$label" "$rc" $((SECONDS - start)); cat "$log"; } >>"$runlog"
  if [ "$rc" = 0 ]; then
    printf '  %s✓%s %s %s%s%s\n' "$G" "$R" "$label" "$D" "$(dur $((SECONDS - start)))" "$R"
    highlights <"$log"
  else
    printf '  %s✗%s %s %s%s%s\n' "$E" "$R" "$label" "$D" "$(dur $((SECONDS - start)))" "$R"
    grep -v '^\s*$' "$log" | tail -n 25 | short 160 | sed "s/^/      $D/; s/\$/$R/"
  fi
  rm -f "$log"
  return "$rc"
}

highlights() {
  sed -nE \
    -e 's/^INFO: //' \
    -e 's/^Updating ([0-9a-f]+)\.\.([0-9a-f]+).*/pulled \1 → \2/p' \
    -e 's/^modifying secrets: (.*)/system secrets changed: \1/p' \
    -e 's/^adding secrets: (.*)/system secrets added: \1/p' \
    -e 's/^restarting the following units: (.*)/restarted: \1/p' \
    -e 's/^starting the following units: (.*)/started: \1/p' \
    -e 's/^reloading the following units: (.*)/reloaded: \1/p' \
    -e 's/^(Restarting|Starting) units: (.*)/user units \L\1\E: \2/p' \
    -e 's/^finished switching to system configuration (.*)/system → \1/p' \
    -e 's/^→ (.*)/\1/p' |
    short 110 | sed "s/^/      $D/; s/\$/$R/"
}

registries() {
  local kind cfg log paths args=()
  log=$(mktemp)
  for kind in homeConfigurations nixosConfigurations; do
    while read -r cfg; do
      args+=("$flake#$kind.\"$cfg\".config.t3os.secretsRegistry")
    done < <(nix eval --json "$flake#$kind" --apply builtins.attrNames 2>>"$log" | jq -r '.[]')
  done
  paths=$(nix build --no-link --print-out-paths "${args[@]}" 2>>"$log") || {
    grep -v -e '^trace: warning' -e '^warning' "$log" >&2
    rm -f "$log"
    return 1
  }
  rm -f "$log"
  xargs cat <<<"$paths" | jq -s .
}

load() {
  if [ "$live" = 1 ]; then
    printf '%s  evaluating the flake…%s' "$D" "$R"
    reg=$(registries)
    printf '\r\033[K'
  else
    reg=$(registries)
  fi
  all=$(jq '[.[].secrets | to_entries[]] | group_by(.key)
      | map({key: .[0].key, value: ((map(select(.value.rotate != null)) + .)[0].value)})
      | from_entries' <<<"$reg")
}

group_of() { jq -c --arg n "$1" '.[$n].rotate.group // [$n]' <<<"$all"; }

targets() {
  jq -c --argjson keys "$1" --arg here "$here" '
    def pick($c): [$keys[] as $k | select($c.paths[$k] != null) | {key: $k, path: $c.paths[$k], restarts: ($c.restarts[$k] // [])}];
    (map(select(.kind == "system")) | map({key: .host, value: .}) | from_entries) as $sys
    | [.[] | select(.kind == "home") | . as $h
        | {installation, host, here: (.installation == $here), home: pick($h), system: (if $sys[$h.host] then pick($sys[$h.host]) else [] end)}
        | select((.home | length) + (.system | length) > 0)]
    | sort_by(.here)' <<<"$reg"
}

target_names() { jq -r 'map(.installation) | join(", ")' <<<"$1"; }

last_rotation() { git -C "$repo" log -1 --format="${1:-%cs %h}" --grep="^rotate $2\$" 2>/dev/null || true; }

describe_targets() {
  local t=$1 tag=${label:-} inst where restarts
  while IFS=$'\t' read -r inst where restarts; do
    printf '  %s%-10s%s %s%s%s  %s%s%s\n' "$D" "$tag" "$R" "$A" "$inst" "$R" "$D" "$where" "$R"
    if [ -n "$restarts" ]; then note "           restarts $restarts"; fi
    tag=""
  done < <(jq -r '.[] | [
      .installation + (if .here then " (here)" else "" end),
      ((if (.home | length) > 0 then ["home: " + (.home | map(.key) | join(" "))] else [] end)
       + (if (.system | length) > 0 then ["system: " + (.system | map(.key) | join(" "))] else [] end) | join(", ")),
      ([.home[], .system[] | .restarts[]] | unique | join(" "))
    ] | @tsv' <<<"$t")
}

cmd_list() {
  load
  title "Secrets"
  printf '  %s%-22s %-10s %-20s %s%s\n' "$D" "NAME" "ROTATE" "LAST ROTATED" "DEPLOYS TO" "$R"
  local name file prev="" order last tgt mark
  while IFS=$'\t' read -r file name order; do
    if [ "$file" != "$prev" ]; then
      printf '  %s%s%s\n' "$A" "$file" "$R"
      prev=$file
    fi
    last=$(last_rotation '%cs %h' "$name")
    tgt=$(target_names "$(targets "$(group_of "$name")")")
    mark=" "
    [ -d "$rot_root/$name" ] && mark="${Y}●${R}"
    if [ "$order" = "-" ]; then
      printf '  %s %s%-21s %-10s %-20s %s%s\n' "$mark" "$D" "$name" "-" "${last:--}" "$tgt" "$R"
    else
      printf '  %s %-21s %-10s %-20s %s\n' "$mark" "$name" "$order" "${last:--}" "$tgt"
    fi
  done < <(jq -r 'to_entries[] | [.value.file, .key, (if .value.rotate == null then "-" else .value.rotate.order end)] | @tsv' <<<"$all" | sort)
  local plain
  plain=$(jq -r --argjson known "$all" '[.[].paths | keys[]] | unique[] | . as $k | select(($known | has($k)) | not)' <<<"$reg" | paste -sd' ' -)
  if [ -n "$plain" ]; then
    printf '  %splain sops.secrets%s\n' "$A" "$R"
    printf '%s\n' "$plain" | fold -s -w 90 | sed "s/^/    $D/; s/\$/$R/"
  fi
  [ -d "$rot_root" ] && [ -n "$(ls -A "$rot_root" 2>/dev/null)" ] && printf '\n  %s●%s rotation in progress (t3os secrets status)\n' "$Y" "$R"
  echo
}

cmd_show() {
  local name=${1:-}
  [ -n "$name" ] || usage
  load
  local def keys_json t
  def=$(jq -c --arg n "$name" '.[$n] // empty' <<<"$all")
  [ -n "$def" ] || { echo "no secret named $name (t3os secrets list)" >&2; exit 1; }
  keys_json=$(group_of "$name")
  t=$(targets "$keys_json")
  title "$name"
  row file "$(jq -r .file <<<"$def")"
  row keys "$(jq -r 'join(", ")' <<<"$keys_json")"
  label=used describe_targets "$t"
  if jq -e '.rotate == null' <<<"$def" >/dev/null; then
    row rotate "not rotatable"
  else
    row order "$(jq -r .rotate.order <<<"$def")"
    local s
    for s in new revoke; do
      if jq -e --arg s "$s" '.rotate[$s].script' <<<"$def" >/dev/null; then
        row "$s" "script $(jq -r --arg s "$s" '.rotate[$s].script' <<<"$def" | short)"
      elif jq -e --arg s "$s" '.rotate[$s].prompt' <<<"$def" >/dev/null; then
        row "$s" "claude prompt:"
        jq -r --arg s "$s" '.rotate[$s].prompt' <<<"$def" | fold -s -w 80 | sed "s/^/      $D/; s/\$/$R/"
      else
        row "$s" "-"
      fi
    done
  fi
  if [ -d "$rot_root/$name" ]; then
    row status "${Y}rotating, stopped after step $(cat "$rot_root/$name/phase")${R}"
  fi
  title "History"
  local h
  h=$(git -C "$repo" log --format='%cs  %h  %s' --grep="^rotate $name\$" | head -n 10)
  if [ -n "$h" ]; then mapfile -t lines <<<"$h"; printf "  %s\n" "${lines[@]}"; else echo "  never rotated"; fi
  echo
}

cmd_status() {
  title "Rotations in progress"
  local any=0 d
  for d in "$rot_root"/*/; do
    [ -d "$d" ] || continue
    any=1
    printf '  %s●%s %s  %sstopped after %s, started from %s%s\n' "$Y" "$R" "$(basename "$d")" "$D" "$(cat "$d/phase")" "$(cut -c1-8 "$d/base")" "$R"
  done
  [ "$any" = 1 ] || echo "  none"
  title "Recent logs"
  local logs
  logs=$(find "$log_root" -name '*.log' -printf '%T@ %p\n' 2>/dev/null | sort -rn | head -n 5 | cut -d' ' -f2- || true)
  if [ -n "$logs" ]; then mapfile -t lines <<<"${logs//$HOME/\~}"; printf "  %s\n" "${lines[@]}"; else echo "  none"; fi
  echo
}

decrypt_to() {
  local src=$1 dir=$2 k
  mkdir -p "$dir"
  for k in "${keys[@]}"; do
    sops -d --extract "[\"$k\"]" "$src" >"$dir/$k"
  done
}

ask_claude() {
  local step=$1 prompt=$2 schema text out
  pgrep -f -- '--class=claude-chrome' >/dev/null || {
    echo "→ starting claude-chrome"
    setsid claude-chrome >/dev/null 2>&1 &
    sleep 5
  }
  if [ "$step" = new ]; then
    schema=$(jq -c '{type: "object", properties: (map({key: ., value: {type: "string"}}) | from_entries), required: ., additionalProperties: false}' <<<"$keys_json")
  else
    schema='{"type":"object","properties":{"ok":{"type":"boolean"},"detail":{"type":"string"}},"required":["ok"],"additionalProperties":false}'
  fi
  text="You are running the \"$step\" step of rotating the secret $name (keys: ${keys[*]}) on Flo's t3os.
Old values are files named after each key in $T3_SECRET_OLD; in the revoke step the new values are in $T3_SECRET_NEW. Read them only when you need them to find or enter a credential, and never write them anywhere else.
Use the Chrome tools in the claude-chrome window for anything on the web.
$(if [ "$step" = new ]; then echo "Answer with the new value for every key."; else echo "Answer ok=true only once the old values no longer work."; fi)

Task: $prompt"
  echo "→ asking claude ($step)"
  out=$(cd "$work" && claude -p --chrome --dangerously-skip-permissions --output-format json --json-schema "$schema" "$text" </dev/null)
  echo "→ claude finished after $(jq -r '.num_turns // "?"' <<<"$out") turns"
  jq -c '.structured_output // empty' <<<"$out" >"$work/claude.json"
}

step_new() {
  local script prompt
  script=$(jq -r '.rotate.new.script // empty' <<<"$def")
  prompt=$(jq -r '.rotate.new.prompt // empty' <<<"$def")
  if [ -n "$script" ]; then
    echo "→ running $(short <<<"$script")"
    "$script" >"$work/values.json"
  elif [ -n "$prompt" ]; then
    ask_claude new "$prompt"
    mv "$work/claude.json" "$work/values.json"
  else
    echo "$name has no new script or prompt"
    return 1
  fi
  jq -e --argjson k "$keys_json" 'type == "object" and (keys | sort) == ($k | sort) and all(.[]; type == "string" and length > 0)' "$work/values.json" >/dev/null || {
    echo "the new step must print a JSON object with a non-empty string for each of: ${keys[*]}"
    return 1
  }
  local k
  for k in "${keys[@]}"; do
    sops set "$flake/$file" "[\"$k\"]" "$(jq -c --arg k "$k" '.[$k]' "$work/values.json")"
  done
  rm -f "$work/values.json"
}

step_commit() {
  git -C "$repo" commit -q -m "rotate $name" -- "nixos/$file"
  echo "→ committed $(git -C "$repo" rev-parse --short HEAD) rotate $name"
  git -C "$repo" push -q 2>/dev/null || { git -C "$repo" pull --rebase --autostash -q && git -C "$repo" push -q; }
  echo "→ pushed to $(git -C "$repo" rev-parse --abbrev-ref '@{upstream}')"
}

ssh_target() {
  local inst=$1 user ip knock
  user=$(jq -r --arg i "$inst" '.[$i].user // empty' "$flake/.registry.json")
  ip=$(jq -r --arg i "$inst" '.[$i].ip // empty' "$flake/.registry.json")
  knock=$(jq -r --arg i "$inst" '.[$i].knock // false' "$flake/.registry.json")
  [ -n "$user" ] && [ -n "$ip" ] || {
    echo "no ssh entry for $inst in .registry.json"
    return 1
  }
  if [ "$knock" = true ] && [ -n "${T3_KNOCK:-}" ]; then
    echo "→ knocking on $ip"
    "$T3_KNOCK" "$ip" >/dev/null
  fi
  ssh_dest="$user@$ip"
}

deploy_one() {
  local inst=$1 ssh_dest
  if [ "$inst" = "$here" ]; then
    t3os rebuild
  else
    ssh_target "$inst"
    ssh -o BatchMode=yes "$ssh_dest" 'cd ~/repos/personal/dotfiles && git pull --ff-only && cd nixos && t3os rebuild'
  fi
}

fingerprints() {
  local inst=$1 ssh_dest script kind key path
  script=$(jq -r --arg i "$inst" '.[] | select(.installation == $i) | (.home[] | "h \(.key) \(.path)"), (.system[] | "s \(.key) \(.path)")' <<<"$tgts" |
    while read -r kind key path; do
      if [ "$kind" = s ]; then
        printf 'echo "%s system $(sudo -n sha256sum %q 2>/dev/null | cut -c1-8)"\n' "$key" "$path"
      else
        printf 'echo "%s home $(sha256sum %q 2>/dev/null | cut -c1-8)"\n' "$key" "$path"
      fi
    done)
  if [ "$inst" = "$here" ]; then
    bash -c "$script"
  else
    ssh_target "$inst" >/dev/null
    ssh -o BatchMode=yes "$ssh_dest" "bash -c $(printf %q "$script")"
  fi
}

step_verify() {
  local inst key kind got want bad=0
  decrypt_to "$flake/$file" "$work/new"
  while read -r inst; do
    while read -r key kind got; do
      want=$(fp "$work/new/$key")
      if [ "$got" = "$want" ]; then
        echo "→ $inst $kind $key $got ok"
      else
        echo "→ $inst $kind $key has ${got:-nothing}, expected $want"
        bad=1
      fi
    done < <(fingerprints "$inst")
  done < <(jq -r '.[].installation' <<<"$tgts")
  return "$bad"
}

step_revoke() {
  local script prompt
  script=$(jq -r '.rotate.revoke.script // empty' <<<"$def")
  prompt=$(jq -r '.rotate.revoke.prompt // empty' <<<"$def")
  decrypt_to "$flake/$file" "$work/new"
  if [ -n "$script" ]; then
    echo "→ running $(short <<<"$script")"
    "$script"
  elif [ -n "$prompt" ]; then
    ask_claude revoke "$prompt"
    jq -e '.ok == true' "$work/claude.json" >/dev/null || {
      echo "revoke did not confirm: $(jq -r '.detail // ""' "$work/claude.json")"
      return 1
    }
    echo "→ $(jq -r '.detail // "revoked"' "$work/claude.json")"
  else
    echo "→ nothing to revoke"
  fi
}

step_label() {
  case "$1" in
    new) echo "new values" ;;
    commit) echo "commit and push" ;;
    deploy) echo "deploy" ;;
    verify) echo "verify on every target" ;;
    revoke) echo "revoke old values" ;;
  esac
}

step_detail() {
  local s
  case "$1" in
    new | revoke)
      if jq -e --arg s "$1" '.rotate[$s].script' <<<"$def" >/dev/null; then
        s="script $(jq -r --arg s "$1" '.rotate[$s].script' <<<"$def" | short 50)"
      elif jq -e --arg s "$1" '.rotate[$s].prompt' <<<"$def" >/dev/null; then
        s="claude with chrome"
      else
        s="nothing to do"
      fi
      echo "$s"
      ;;
    commit) echo "rotate $name → $(git -C "$repo" rev-parse --abbrev-ref '@{upstream}' 2>/dev/null || echo origin)" ;;
    deploy) jq -r 'map(.installation + (if .here then " (here)" else "" end)) | join(", then ")' <<<"$tgts" ;;
    verify) echo "compare fingerprints of ${keys[*]}" ;;
  esac
}

cmd_rotate() {
  local dry=0 yes=0 arg
  verbose=0
  name=""
  for arg in "$@"; do
    case "$arg" in
      --dry-run | -n) dry=1 ;;
      -y | --yes) yes=1 ;;
      -v | --verbose) verbose=1 ;;
      -*) usage ;;
      *) name=$arg ;;
    esac
  done
  load
  if [ -z "$name" ]; then
    name=$(jq -r 'to_entries[] | select(.value.rotate != null) | .key' <<<"$all" | fzf --height=10 --layout=reverse --prompt 'rotate> ') || exit 0
  fi
  def=$(jq -c --arg n "$name" '.[$n] // empty' <<<"$all")
  [ -n "$def" ] || { echo "no secret named $name (t3os secrets list)" >&2; exit 1; }
  jq -e '.rotate != null' <<<"$def" >/dev/null || { echo "$name has no rotate settings" >&2; exit 1; }
  file=$(jq -r '.file' <<<"$def")
  keys_json=$(group_of "$name")
  mapfile -t keys < <(jq -r '.[]' <<<"$keys_json")
  tgts=$(targets "$keys_json")
  local order steps state phase base last
  order=$(jq -r '.rotate.order' <<<"$def")
  case "$order" in
    none) steps=(new commit deploy verify) ;;
    deploy-then-revoke) steps=(new commit deploy verify revoke) ;;
    revoke-then-deploy) steps=(new commit revoke deploy verify) ;;
  esac
  state="$rot_root/$name"
  phase=start
  [ -s "$state/phase" ] && phase=$(cat "$state/phase")

  title "Rotate $name"
  row file "$file"
  row keys "${keys[*]}"
  row order "$order"
  last=$(last_rotation '%cs %h (%cr)' "$name")
  row last "${last:-never}"
  label=targets describe_targets "$tgts"
  [ "$phase" != start ] && row resume "${Y}continuing after step $phase${R}"

  title "Plan"
  local i=0 s done_=1
  [ "$phase" = start ] && done_=0
  for s in "${steps[@]}"; do
    i=$((i + 1))
    if [ "$done_" = 1 ]; then
      printf '  %s%d %-24s done%s\n' "$D" "$i" "$(step_label "$s")" "$R"
      [ "$s" = "$phase" ] && done_=0
    else
      printf '  %s%d%s %-24s %s%s%s\n' "$A" "$i" "$R" "$(step_label "$s")" "$D" "$(step_detail "$s")" "$R"
    fi
  done
  echo
  [ "$dry" = 1 ] && exit 0
  if [ "$yes" = 0 ] && [ -t 0 ]; then
    read -r -p "  Proceed? [y/N] " arg
    [[ "$arg" =~ ^[yY] ]] || exit 0
  fi

  mkdir -p "$state" "$log_root"
  chmod 700 "$state_root" "$state"
  if [ "$phase" = start ]; then
    git -C "$repo" diff --quiet HEAD -- "nixos/$file" || { echo "nixos/$file has uncommitted changes" >&2; exit 1; }
    git -C "$repo" rev-parse HEAD >"$state/base"
    echo start >"$state/phase"
  fi
  base=$(cat "$state/base")
  runlog="$log_root/$name-$(date +%Y%m%d-%H%M%S).log"
  : >"$runlog"
  chmod 600 "$runlog"

  work=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/t3-secret.XXXXXX")
  chmod 700 "$work"
  trap 'rm -rf "$work"' EXIT
  git -C "$repo" show "$base:nixos/$file" >"$work/base.${file##*.}"
  decrypt_to "$work/base.${file##*.}" "$work/old"
  export T3_SECRET_NAME="$name" T3_SECRET_KEYS="${keys[*]}" T3_SECRET_OLD="$work/old" T3_SECRET_NEW="$work/new" T3OS_REPO="$repo"

  title "Run"
  emit "$name/started" info "Started rotating $name."
  trap '[ "$BASH_SUBSHELL" = 0 ] && { emit "$name/failed" error "Rotating $name failed in step $current." --attention; printf "\n  %s✗ stopped in %s.%s Fix it and run %st3os secrets rotate %s%s again to continue.\n  %slog %s%s\n\n" "$E" "$current" "$R" "$B" "$name" "$R" "$D" "${runlog/#$HOME/\~}" "$R"; }' ERR
  local started=0 t0=$SECONDS inst k
  [ "$phase" = start ] && started=1
  for s in "${steps[@]}"; do
    if [ "$started" = 0 ]; then
      [ "$s" = "$phase" ] && started=1
      continue
    fi
    current=$s
    case "$s" in
      new)
        task "$(step_label new)" step_new
        decrypt_to "$flake/$file" "$work/new"
        for k in "${keys[@]}"; do
          note "$(printf '%-14s %s → %s  %s chars' "$k" "$(fp "$work/old/$k")" "$(fp "$work/new/$k")" "$(wc -c <"$work/new/$k")")"
        done
        ;;
      commit) task "$(step_label commit)" step_commit ;;
      deploy)
        while read -r inst; do
          task "deploy $inst" deploy_one "$inst"
        done < <(jq -r '.[].installation' <<<"$tgts")
        ;;
      verify) task "$(step_label verify)" step_verify ;;
      revoke) task "$(step_label revoke)" step_revoke ;;
    esac
    echo "$s" >"$state/phase"
  done
  trap - ERR
  rm -rf "$state"
  emit "$name/rotated" info "Rotated $name."
  printf '\n  %s✓ rotated %s%s in %s, %s\n  %slog %s%s\n\n' "$G" "$name" "$R" "$(dur $((SECONDS - t0)))" "$(git -C "$repo" log -1 --format=%h --grep="^rotate $name\$")" "$D" "${runlog/#$HOME/\~}" "$R"
}

case "$cmd" in
  list | "") cmd_list ;;
  show) cmd_show "$@" ;;
  status) cmd_status ;;
  rotate) cmd_rotate "$@" ;;
  *) usage ;;
esac
