{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.module.projects.andamp;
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
      ]
    }
    pub() { mosquitto_pub -h 127.0.0.1 -q 1 "$@" 2>/dev/null; }
    event() {
      pub -t "mutex/$1/event" -m "$(jq -nc --arg ts "$(date +%Y-%m-%dT%H:%M:%S.%3N%:z)" --arg desc "$2" --arg state "$3" \
        '{timestamp: $ts, source: "andamp-mutex-watch", level: "info", attention: false, description: $desc, data: {state: $state}}')"
    }
    declare -A last
    report() {
      local name=$1 state=$2 waiting=$3 desc=$4
      [ "''${last[$name]:-}" = "$state $waiting" ] && return
      pub -r -t "mutex/$name/state" -m "$state" || return
      pub -r -t "mutex/$name/waiting" -m "$waiting" || return
      [ -n "''${last[$name]:-}" ] && event "$name" "$desc" "$state"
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
      case $crdp in
        off) what="crdp is not running" ;;
        free) what="crdp is free" ;;
        busy) what="crdp is running a command" ;;
        held) what="$who holds the crdp screen" ;;
        yours) what="You hold the crdp screen" ;;
      esac
      [ "$waiting" -gt 0 ] && what="$what, $waiting waiting"
      what="$what."
      report crdp "$crdp" "$waiting" "$what"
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
