{
  config,
  lib,
  pkgs,
  ...
}:

let
  fzfThemeArgs = config.t3os.cli.fzfThemeArgs;

  sopsFzf = pkgs.writeShellScriptBin "t3os-sops" ''
    set -euo pipefail

    export REPO_ROOT="$(${pkgs.git}/bin/git rev-parse --show-toplevel 2>/dev/null || echo "$HOME/repos/personal/dotfiles")"
    export SOPS_AGE_KEY_FILE="''${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"

    files=$(${pkgs.findutils}/bin/find "$REPO_ROOT" -path '*/secrets/*.json' -type f | ${pkgs.coreutils}/bin/sort)

    if [[ -z "$files" ]]; then
      echo "No secrets JSON files found."
      exit 0
    fi

    entries=$(echo "$files" | while IFS= read -r f; do
      echo "''${f#$REPO_ROOT/}"
    done)

    selected=$(echo "$entries" | ${pkgs.fzf}/bin/fzf \
      ${fzfThemeArgs} \
      --border-label ' T3 OS SECRETS ' \
      --header-label ' T3 OS SECRETS ' \
      --header 'Select a secrets file to edit' \
      --preview='${pkgs.sops}/bin/sops -d $REPO_ROOT/{} | ${pkgs.bat}/bin/bat -p -l json --color=always' \
      --preview-window=right:60%:wrap \
    ) || exit 0

    exec ${pkgs.sops}/bin/sops "$REPO_ROOT/$selected"
  '';

  sopsRegenerate = pkgs.writeShellScript "t3os-sops-regenerate.sh" ''
    set -euo pipefail
    shopt -s nullglob

    REPO_ROOT="$(${pkgs.git}/bin/git rev-parse --show-toplevel 2>/dev/null || echo "$HOME/repos/personal/dotfiles")"
    export SOPS_AGE_KEY_FILE="''${SOPS_AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"

    mapfile -t files < <(
      ${pkgs.findutils}/bin/find "$REPO_ROOT" -type f -path '*/secrets/*' \
        | ${pkgs.gnugrep}/bin/grep -E '\.(yaml|json|env|ini|ovpn|crt)$' \
        | ${pkgs.coreutils}/bin/sort
    )

    if [[ "''${#files[@]}" -eq 0 ]]; then
      echo "No matching secret files found."
      exit 0
    fi

    cd "$REPO_ROOT/nixos"
    for file in "''${files[@]}"; do
      echo "Updating keys for ''${file#$REPO_ROOT/}"
      ${pkgs.sops}/bin/sops updatekeys -y "$file"
    done
  '';
  secretsCli = pkgs.writeShellApplication {
    name = "t3os-secrets";
    runtimeInputs = [
      pkgs.sops
      pkgs.jq
      pkgs.git
      pkgs.fzf
      pkgs.openssh
      pkgs.procps
      pkgs.util-linux
      pkgs.coreutils
      pkgs.findutils
    ];
    runtimeEnv = {
      T3_LOCAL_INSTALLATION = config.t3os.whoami.installation;
      T3_KNOCK = toString config.t3os.module.core.ssh.knockScript;
    };
    text = builtins.readFile ./secrets.sh;
  };
in
{
  config = lib.mkMerge [
  {
    t3os.secretsRegistry = import ./registry.nix {
      inherit pkgs lib config;
      kind = "home";
    };
  }
  (lib.mkIf config.t3os.module.core.sops.enable {
    sops.secrets = lib.mapAttrs (_: s: { sopsFile = s.file; } // s.sops) config.t3os.secrets;
    sops.age.keyFile = "${config.home.homeDirectory}/.config/sops/age/keys.txt";

    t3os.cli.scripts = [
      {
        command = [ "secrets" ];
        title = "Browse and edit encrypted secrets";
        script = "${sopsFzf}/bin/t3os-sops";
        usage = "Browse and edit all sops-nix secrets in the dotfiles repository.";
      }
      {
        command = [ "secrets" "regenerate" ];
        title = "Re-encrypt all secrets with current .sops.yaml recipients";
        script = sopsRegenerate;
        usage = "Runs `sops updatekeys` on every secret file in the repo so new recipients in .sops.yaml take effect.";
      }
      {
        command = [ "secrets" "list" ];
        title = "List declared secrets and their rotation";
        script = pkgs.writeShellScript "secrets-list.sh" ''exec ${secretsCli}/bin/t3os-secrets list'';
        usage = "Shows every secret declared through t3os.secrets: its file, rotation order, last rotation and the installations a rotation deploys to. Secrets still declared as plain sops.secrets are listed at the end.";
      }
      {
        command = [ "secrets" "rotate" ];
        title = "Rotate a secret end to end";
        script = pkgs.writeShellScript "secrets-rotate.sh" ''exec ${secretsCli}/bin/t3os-secrets rotate "$@"'';
        usage = "`t3os secrets rotate [NAME]` runs the secret's new step, writes the values with sops, commits and pushes, deploys every installation that uses it (remote ones first) and runs the revoke step in the declared order. A failed rotation resumes from the failed step on the next run.";
      }
    ];
  })
  ];
}
