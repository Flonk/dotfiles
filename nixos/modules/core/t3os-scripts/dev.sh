repo="${T3OS_REPO:-$HOME/repos/personal/dotfiles}/nixos"
cache="${XDG_CACHE_HOME:-$HOME/.cache}/t3os-dev"
mkdir -p "$cache/bin"
cfg="$repo#homeConfigurations.$T3OS_INSTALLATION.config"
say() { printf '\033[2m%s\033[0m\n' "$*" >&2; }
log="$cache/build.log"
: > "$log"
fail() { cat "$log" >&2; echo "t3os dev: $1 failed" >&2; exit 1; }

say "evaluating bus messages"
nix eval --json "$cfg.t3os.bus.messages" > "$cache/messages.json.new" 2>>"$log" || fail "evaluating bus messages"
mv "$cache/messages.json.new" "$cache/messages.json"
say "building the t3os dispatcher"
bin=$(nix build --no-link --print-out-paths "$cfg.t3os.cli.devPackage" 2>>"$log") || fail "building the dispatcher"
say "building t3cron"
(cd "$repo/modules/core/eventbus/t3cron" && CARGO_TARGET_DIR="$cache/t3cron-target" nix-shell -p cargo rustc sqlite pkg-config --run "cargo build --release -q") >>"$log" 2>&1 || fail "building t3cron"
ln -sf "$cache/t3cron-target/release/t3cron" "$cache/bin/t3cron"
say "building the tui"
(cd "$repo/modules/core/t3os-scripts/tui" && nix-shell -p go --run "go build -o '$cache/bin/t3os-tui' .") >>"$log" 2>&1 || fail "building the tui"

export PATH="$cache/bin:$PATH"
export T3BUS_MESSAGES="$cache/messages.json"
export T3OS_TUI="$cache/bin/t3os-tui"
exec "$bin/bin/t3os" "$@"
