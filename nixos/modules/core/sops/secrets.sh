set -E
shopt -s inherit_errexit
current=""

repo="${T3OS_REPO:-$HOME/repos/personal/dotfiles}"
flake="$repo/nixos"
export SOPS_AGE_KEY_FILE="${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
state_root="${XDG_STATE_HOME:-$HOME/.local/state}/t3os/secrets/rotating"

cmd="${1:-}"
[ $# -gt 0 ] && shift

usage() {
  cat >&2 <<'USAGE'
usage: t3os secrets list
       t3os secrets rotate [NAME]
USAGE
  exit 2
}

emit() {
  local topic=$1 level=$2 desc=$3
  shift 3
  command -v t3os >/dev/null 2>&1 && t3os bus emit "secrets/$topic" "$level" "$desc" "$@" >/dev/null 2>&1 || true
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

declared() {
  jq '[.[].secrets | to_entries[]] | group_by(.key)
      | map({key: .[0].key, value: ((map(select(.value.rotate != null)) + .)[0].value)})
      | from_entries' <<<"$reg"
}

targets() {
  jq -r --argjson keys "$1" '
    def touches: any(.uses[]; . as $u | $keys | index($u));
    [.[] | select(.kind == "system") | select(touches) | .host] as $hosts
    | .[] | select(.kind == "home") | select(touches or (.host as $h | $hosts | index($h))) | .installation' <<<"$reg" | sort -u
}

cmd_list() {
  reg=$(registries)
  local all
  all=$(declared)
  {
    printf 'SECRET\tFILE\tROTATE\tLAST ROTATED\tDEPLOYS TO\n'
    jq -r 'to_entries[] | [.key, .value.file, (if .value.rotate == null then "-" else .value.rotate.order end)] | @tsv' <<<"$all" |
      while IFS=$'\t' read -r sname sfile sorder; do
        last=$(git -C "$repo" log -1 --format=%cs --grep="^rotate $sname\$" || true)
        sgroup=$(jq -c --arg n "$sname" '.[$n].rotate.group // [$n]' <<<"$all")
        printf '%s\t%s\t%s\t%s\t%s\n' "$sname" "$sfile" "$sorder" "${last:--}" "$(targets "$sgroup" | paste -sd, -)"
      done
    jq -r --argjson known "$all" '[.[].uses[]] | unique[] | . as $k | select(($known | has($k)) | not) | [., "(plain sops.secrets)", "-", "-", "-"] | @tsv' <<<"$reg"
  } | column -t -s $'\t'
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
  out=$(cd "$work" && claude -p --chrome --dangerously-skip-permissions --output-format json --json-schema "$schema" "$text" </dev/null)
  jq -c '.structured_output // empty' <<<"$out"
}

run_step() {
  local step=$1 script prompt out
  script=$(jq -r --arg s "$step" '.rotate[$s].script // empty' <<<"$def")
  prompt=$(jq -r --arg s "$step" '.rotate[$s].prompt // empty' <<<"$def")
  export T3_SECRET_NAME="$name" T3_SECRET_KEYS="${keys[*]}" T3_SECRET_OLD="$work/old" T3_SECRET_NEW="$work/new" T3OS_REPO="$repo"
  if [ -n "$script" ]; then
    out=$("$script")
  elif [ -n "$prompt" ]; then
    out=$(ask_claude "$step" "$prompt")
  elif [ "$step" = revoke ]; then
    return 0
  else
    echo "$name has no new script or prompt" >&2
    return 1
  fi
  if [ "$step" = new ]; then
    jq -e --argjson k "$keys_json" 'type == "object" and (keys | sort) == ($k | sort) and all(.[]; type == "string" and length > 0)' <<<"$out" >/dev/null || {
      echo "the new step must print a JSON object with a non-empty string for each of: ${keys[*]}" >&2
      return 1
    }
    printf '%s' "$out"
  elif [ -n "$prompt" ]; then
    jq -e '.ok == true' <<<"$out" >/dev/null || {
      echo "revoke did not confirm: $(jq -r '.detail // ""' <<<"$out")" >&2
      return 1
    }
  fi
}

quiet() {
  local log rc=0
  log=$(mktemp)
  "$@" >"$log" 2>&1 || rc=$?
  [ "$rc" = 0 ] || tail -n 40 "$log" >&2
  rm -f "$log"
  return "$rc"
}

deploy() {
  local inst user ip knock local_inst="${T3_LOCAL_INSTALLATION:-}" remote=() mine=0
  while read -r inst; do
    [ -n "$inst" ] || continue
    if [ "$inst" = "$local_inst" ]; then mine=1; else remote+=("$inst"); fi
  done < <(targets "$keys_json")
  for inst in "${remote[@]}"; do
    user=$(jq -r --arg i "$inst" '.[$i].user // empty' "$flake/.registry.json")
    ip=$(jq -r --arg i "$inst" '.[$i].ip // empty' "$flake/.registry.json")
    knock=$(jq -r --arg i "$inst" '.[$i].knock // false' "$flake/.registry.json")
    [ -n "$user" ] && [ -n "$ip" ] || {
      echo "no ssh entry for $inst in .registry.json" >&2
      return 1
    }
    echo "→ deploying $inst ($user@$ip)"
    [ "$knock" = true ] && [ -n "${T3_KNOCK:-}" ] && "$T3_KNOCK" "$ip" >/dev/null
    quiet ssh -o BatchMode=yes "$user@$ip" 'cd ~/repos/personal/dotfiles && git pull --ff-only -q && cd nixos && t3os rebuild'
  done
  if [ "$mine" = 1 ]; then
    echo "→ deploying $local_inst (here)"
    quiet t3os rebuild
  fi
}

commit() {
  git -C "$repo" commit -q -m "rotate $name" -- "nixos/$file"
  git -C "$repo" push -q 2>/dev/null || { git -C "$repo" pull --rebase --autostash -q && git -C "$repo" push -q; }
}

cmd_rotate() {
  reg=$(registries)
  local all
  all=$(declared)
  name="${1:-}"
  if [ -z "$name" ]; then
    name=$(jq -r 'to_entries[] | select(.value.rotate != null) | .key' <<<"$all" | fzf --height=10 --layout=reverse --prompt 'rotate> ') || exit 0
  fi
  def=$(jq -c --arg n "$name" '.[$n] // empty' <<<"$all")
  [ -n "$def" ] || { echo "no secret named $name (t3os secrets list)" >&2; exit 1; }
  jq -e '.rotate != null' <<<"$def" >/dev/null || { echo "$name has no rotate settings" >&2; exit 1; }
  file=$(jq -r '.file' <<<"$def")
  keys_json=$(jq -c '.rotate.group' <<<"$def")
  mapfile -t keys < <(jq -r '.[]' <<<"$keys_json")
  local order steps state phase base
  order=$(jq -r '.rotate.order' <<<"$def")
  case "$order" in
    none) steps=(new commit deploy) ;;
    deploy-then-revoke) steps=(new commit deploy revoke) ;;
    revoke-then-deploy) steps=(new commit revoke deploy) ;;
  esac

  state="$state_root/$name"
  mkdir -p "$state"
  chmod 700 "$state"
  if [ -s "$state/base" ]; then
    base=$(cat "$state/base")
    phase=$(cat "$state/phase")
    echo "resuming the rotation of $name after step $phase"
  else
    git -C "$repo" diff --quiet HEAD -- "nixos/$file" || { echo "nixos/$file has uncommitted changes" >&2; exit 1; }
    base=$(git -C "$repo" rev-parse HEAD)
    phase=start
    echo "$base" >"$state/base"
    echo start >"$state/phase"
  fi

  work=$(mktemp -d "${XDG_RUNTIME_DIR:-/tmp}/t3-secret.XXXXXX")
  chmod 700 "$work"
  trap 'rm -rf "$work"' EXIT
  git -C "$repo" show "$base:nixos/$file" >"$work/base.${file##*.}"
  decrypt_to "$work/base.${file##*.}" "$work/old"

  emit "$name/started" info "Started rotating $name."
  trap '[ "$BASH_SUBSHELL" = 0 ] && emit "$name/failed" error "Rotating $name failed in step $current." --attention' ERR
  local started=0 step
  [ "$phase" = start ] && started=1
  for step in "${steps[@]}"; do
    if [ "$started" = 0 ]; then
      [ "$step" = "$phase" ] && started=1
      continue
    fi
    echo "→ $step"
    current=$step
    case "$step" in
      new)
        local values k
        values=$(run_step new)
        for k in "${keys[@]}"; do
          sops set "$flake/$file" "[\"$k\"]" "$(jq -c --arg k "$k" '.[$k]' <<<"$values")"
        done
        ;;
      commit) commit ;;
      deploy) deploy ;;
      revoke)
        decrypt_to "$flake/$file" "$work/new"
        run_step revoke >/dev/null
        ;;
    esac
    echo "$step" >"$state/phase"
  done
  rm -rf "$state"
  emit "$name/rotated" info "Rotated $name."
  echo "rotated $name"
}

case "$cmd" in
  list) cmd_list ;;
  rotate) cmd_rotate "$@" ;;
  *) usage ;;
esac
