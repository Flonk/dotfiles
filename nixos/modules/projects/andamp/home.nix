{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.module.projects.andamp;
  t3cron = import ../../core/eventbus/t3cron/package.nix { inherit pkgs; };
  mutexWatch = pkgs.writeShellScript "andamp-mutex-watch" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.findutils
        pkgs.gnugrep
        pkgs.iproute2
        pkgs.procps
        pkgs.jq
        pkgs.mosquitto
        t3cron
      ]
    }
    pub() { mosquitto_pub -h 127.0.0.1 -q 1 "$@" 2>/dev/null; }
    declare -A last
    report() {
      local name=$1 state=$2 waiting=$3 holder=$4
      [ "''${last[$name]:-}" = "$state $waiting" ] && return
      if [ -z "''${last[$name]:-}" ]; then
        [ "$(mosquitto_sub -h 127.0.0.1 -t "project/3it/$name/state" --retained-only -C 1 -W 1 2>/dev/null | jq -r '"\(.data.state) \(.data.waiting)"' 2>/dev/null)" = "$state $waiting" ] && { last[$name]="$state $waiting"; return; }
      fi
      t3cron emit "project/3it/$name/state" --source andamp-mutex-watch \
        --data "$(jq -nc --arg state "$state" --arg holder "$holder" --argjson waiting "$waiting" '{state: $state, holder: $holder, waiting: $waiting}')" >/dev/null 2>&1 || return
      last[$name]="$state $waiting"
    }
    while true; do
      d="''${XDG_RUNTIME_DIR:-/tmp}/crdp"
      crdp=free
      if [ -e "$d/queue.lock" ] && [ $(( $(date +%s) - $(stat -c %Y "$d/queue.lock") )) -lt 10 ]; then crdp=busy; fi
      who=$(find "$d" -maxdepth 1 -regex '.*/transaction-[0-9a-f]+' -exec jq -r '.id // empty' {} + 2>/dev/null | head -1)
      if [ -n "$who" ]; then crdp=held; fi
      if [ "$who" = t3os ]; then crdp=yours; fi
      if [ $crdp = free ] && ! { [ -s "$d/freerdp.pid" ] && kill -0 "$(cat "$d/freerdp.pid")" 2>/dev/null; }; then crdp=off; fi
      waiting=$(find "$d/queue" -type f -newermt "-10 seconds" 2>/dev/null | wc -l)
      report rdp "$crdp" "$waiting" "$who"
      sleep 1
    done
  '';
in
{
  imports = [
    ./CEFKM/home.nix
    ./CEIFRS/home.nix
    ./modules/vpn3it/home.nix
  ];

  config = lib.mkMerge [
    {
    }
    (lib.mkIf (cfg.enable || cfg.doubletunnel) {
      sops.secrets.andamp-vpn = {
        format = "binary";
        sopsFile = ./secrets/andamp-vpn.ovpn;
      };

      sops.secrets.andamp-vpn-user = {
        sopsFile = ./secrets/andamp-vpn-auth.json;
      };

      sops.secrets.andamp-vpn-pass = {
        sopsFile = ./secrets/andamp-vpn-auth.json;
      };
    })
    (lib.mkIf cfg.enable {
      programs.ssh.settings."ssh.dev.azure.com" = {
        IdentityFile = "~/.ssh/id_rsa";
        KexAlgorithms = "+diffie-hellman-group14-sha256,diffie-hellman-group16-sha512,diffie-hellman-group-exchange-sha256";
      };

      systemd.user.services.andamp-mutex-watch = {
        Unit.Description = "Publish the crdp mutex state onto the bus";
        Service = {
          ExecStart = "${mutexWatch}";
          Restart = "always";
          RestartSec = "5s";
        };
        Install.WantedBy = [ "default.target" ];
      };
    })
  ];
}
