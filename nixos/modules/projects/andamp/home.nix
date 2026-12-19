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
      pub -r -t "mutex/$name/state" -m "$state" || return
      pub -r -t "mutex/$name/waiting" -m "$waiting" || return
      [ -n "''${last[$name]:-}" ] && t3cron emit "mutex/$name/event" --source andamp-mutex-watch \
        --data "$(jq -nc --arg state "$state" --arg holder "$holder" --argjson waiting "$waiting" '{state: $state, holder: $holder, waiting: $waiting}')" >/dev/null 2>&1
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
      report crdp "$crdp" "$waiting" "$who"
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
      t3os.bus.messages = {
        "mutex/+/state" = {
          kind = "state";
          summary = "Who holds a shared resource.";
          value = "vpn3it: held or free. crdp: off, free, busy, held or yours";
        };
        "mutex/+/waiting" = {
          kind = "state";
          value = "number of queued crdp clients";
        };
        "mutex/vpn3it/release" = {
          kind = "command";
          summary = "A priority host asks the holder to drop the 3it VPN.";
          value = "name of the asking host";
        };
        "mutex/crdp/event" = {
          summary = "The crdp screen changed hands.";
          data = {
            state = "string";
            holder = "string";
            waiting = "integer";
          };
          text = {
            by = "state";
            cases = {
              off = "crdp is not running[, {waiting} waiting{waiting?}].";
              free = "crdp is free[, {waiting} waiting{waiting?}].";
              busy = "crdp is running a command[, {waiting} waiting{waiting?}].";
              held = "{holder} holds the crdp screen[, {waiting} waiting{waiting?}].";
              yours = "You hold the crdp screen[, {waiting} waiting{waiting?}].";
            };
          };
          icon = "󰢹";
        };
        "mutex/vpn3it/event" = {
          summary = "The 3it VPN was taken, dropped or handed to a priority host.";
          level = {
            by = "state";
            cases.released = "warn";
            default = "info";
          };
          data = {
            state = "string";
            who = "string?";
          };
          text = {
            by = "state";
            cases = {
              held = "3it VPN connected.";
              free = "3it VPN disconnected.";
              released = "Released 3it VPN for {who}.";
            };
          };
          icon = "󰖂";
        };
        "vpn3it/connecting" = {
          data.through = "string";
          text = "Connecting 3it VPN[ through {through}].";
          icon = "󰖂";
        };
        "vpn3it/disconnecting" = {
          data.through = "string";
          text = "Disconnecting 3it VPN[ through {through}].";
          icon = "󰖂";
        };
      };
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
