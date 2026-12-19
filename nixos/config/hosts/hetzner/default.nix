{
  config,
  lib,
  pkgs,
  ...
}:
{
  imports = [
    ../../../types
    ../common.nix
    ./hetzner-hardware.nix
    ./hetzner-hostconfig.nix
  ];

  nixpkgs.hostPlatform = lib.mkDefault "x86_64-linux";
  system.stateVersion = "24.11";

  programs.nix-ld.enable = true;

  services.journald.settings.Journal.SystemMaxUse = "500M";

  systemd.services.nix-prune = {
    description = "Keep the last two generations of every profile and collect garbage";
    serviceConfig.Type = "oneshot";
    path = [ config.nix.package ];
    script = ''
      nix-env --profile /nix/var/nix/profiles/system --delete-generations +2
      for profile in /home/*/.local/state/nix/profiles/* /root/.local/state/nix/profiles/* /nix/var/nix/profiles/per-user/*/*; do
        case "$profile" in
          *-link) continue ;;
        esac
        if [ -L "$profile" ]; then
          nix-env --profile "$profile" --delete-generations +2
        fi
      done
      nix-collect-garbage
    '';
  };

  systemd.timers.nix-prune = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "weekly";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };

  services.openssh = {
    ports = [
      22
      443
    ];
    openFirewall = false;
  };

  environment.systemPackages = [
    (pkgs.writeShellScriptBin "tuersteher" ''
      set -euo pipefail
      IPT="${pkgs.iptables}/bin/iptables"
      RULE=(nixos-fw -p tcp -m multiport --dports 22,443 -m comment --comment tuersteher -j nixos-fw-accept)
      sudo systemctl stop tuersteher-close.timer 2>/dev/null || true
      sudo $IPT -D "''${RULE[@]}" 2>/dev/null || true
      if [ "''${1:-open}" = "close" ]; then
        echo "ssh closed"
        exit 0
      fi
      sudo $IPT -I "''${RULE[@]}"
      sudo ${pkgs.systemd}/bin/systemd-run --quiet --collect --unit tuersteher-close --on-active=120 $IPT -D "''${RULE[@]}"
      echo "ssh on 22 and 443 open for 2 minutes"
    '')
  ];

  security.sudo.extraRules = [
    {
      users = [ "claude" ];
      commands = [ { command = "ALL"; options = [ "NOPASSWD" ]; } ];
    }
  ];
}
