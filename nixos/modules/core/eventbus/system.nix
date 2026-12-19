{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.module.core.eventbus;
  host = config.t3os.whoami.host;
  t3cron = import ./t3cron/package.nix { inherit pkgs; };
  registry = lib.importJSON ../../../.registry.json;
  peers = lib.filter (h: h != host) (map (n: lib.last (lib.splitString "-" n)) (lib.attrNames registry));
  forward = pkgs.writeShellApplication {
    name = "t3bus-ntfy-forward";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.jq
      pkgs.mosquitto
    ];
    runtimeEnv = {
      T3BUS_HOST = host;
      T3BUS_PEERS = lib.concatStringsSep " " peers;
      T3BUS_RULES = pkgs.writeText "t3bus-ntfy-rules.json" (builtins.toJSON cfg.push.rules);
    };
    text = builtins.readFile ./ntfy-forward.sh;
  };
  nmEvents = pkgs.writeShellScript "t3bus-networkmanager" ''
    export PATH=${
      lib.makeBinPath [
        pkgs.coreutils
        pkgs.jq
        t3cron
      ]
    }
    iface=$1
    action=$2
    case "$iface" in lo | veth* | docker* | br-* | virbr*) exit 0 ;; esac
    case "$action" in up | down | vpn-up | vpn-down) ;; *) exit 0 ;; esac
    t3cron emit "network/$iface/$action" --source networkmanager \
      --data "$(jq -nc --arg iface "$iface" --arg name "''${CONNECTION_ID:-$iface}" '{iface: $iface, name: $name}')" 2>/dev/null || true
  '';
in
{
  config = lib.mkMerge [
  (lib.mkIf cfg.enable {
    t3os.bus.messages."network/+/+" = {
      summary = "NetworkManager brought a connection up or down.";
      data = {
        iface = "string";
        name = "string";
      };
      text = {
        by = "topic.2";
        cases = {
          up = "{name} connected.";
          down = "{name} disconnected.";
          vpn-up = "VPN {name} connected.";
          vpn-down = "VPN {name} disconnected.";
        };
      };
      detail = "{iface}";
      icon = "󰖩";
    };
    environment.etc."t3bus/messages.json".text = builtins.toJSON config.t3os.bus.messages;

    services.mosquitto = {
      enable = true;
      settings.queue_qos0_messages = true;
      bridges = lib.mkIf (cfg.upstream != null) {
        upstream = {
          addresses = [
            {
              address = "127.0.0.1";
              port = 18830;
            }
          ];
          topics = [ ''# out 1 "" ${host}/'' ];
          settings = {
            cleansession = false;
            local_clientid = "${host}-bridge-local";
            remote_clientid = "${host}-bridge";
            restart_timeout = "5 60";
            try_private = true;
          };
        };
      };
      listeners = [
        {
          address = "127.0.0.1";
          port = 1883;
          omitPasswordAuth = true;
          acl = [ "topic readwrite #" ];
          settings.allow_anonymous = true;
        }
      ];
    };

    networking.networkmanager.dispatcherScripts = [
      {
        source = nmEvents;
        type = "basic";
      }
    ];
  })
  (lib.mkIf cfg.push.enable {
    t3os.secrets.ntfy-token = {
      file = ./secrets/ntfy.json;
      sops.restartUnits = [ "t3bus-ntfy-forward.service" ];
      rotate = {
        group = [
          "ntfy-token"
          "ntfy-env"
        ];
        order = "none";
        new.script = pkgs.writeShellScript "ntfy-token-new" ''
          set -eu
          token="tk_$(${pkgs.coreutils}/bin/head -c 512 /dev/urandom | ${pkgs.coreutils}/bin/tr -dc a-z0-9 | ${pkgs.coreutils}/bin/cut -c1-29)"
          [ ''${#token} -eq 32 ]
          env="$T3_SECRET_OLD/../ntfy-env.new"
          ${pkgs.gnused}/bin/sed -E "s/tk_[a-z0-9]+/$token/" "$T3_SECRET_OLD/ntfy-env" >"$env"
          ${pkgs.gnugrep}/bin/grep -q "$token" "$env"
          ${pkgs.jq}/bin/jq -nc --arg token "$token" --rawfile env "$env" '{"ntfy-token": $token, "ntfy-env": $env}'
        '';
      };
    };
    t3os.secrets.ntfy-env = {
      file = ./secrets/ntfy.json;
      sops.restartUnits = [ "ntfy-sh.service" ];
    };

    services.ntfy-sh = {
      enable = true;
      environmentFile = config.sops.secrets.ntfy-env.path;
      settings = {
        base-url = "https://${cfg.push.domain}:${toString cfg.push.port}";
        listen-http = "127.0.0.1:2586";
        behind-proxy = true;
        auth-default-access = "deny-all";
        enable-signup = false;
        web-root = "disable";
        visitor-request-limit-exempt-hosts = "127.0.0.1";
      };
    };

    services.caddy = {
      enable = true;
      virtualHosts."${cfg.push.domain}:${toString cfg.push.port}".extraConfig = ''
        reverse_proxy 127.0.0.1:2586
      '';
    };

    networking.firewall.allowedTCPPorts = [
      80
      cfg.push.port
    ];

    systemd.services.t3bus-ntfy-forward = {
      description = "Forward whitelisted bus events to ntfy";
      wantedBy = [ "multi-user.target" ];
      after = [
        "network.target"
        "ntfy-sh.service"
      ];
      wants = [ "ntfy-sh.service" ];
      serviceConfig = {
        ExecStart = lib.getExe forward;
        DynamicUser = true;
        LoadCredential = "token:${config.sops.secrets.ntfy-token.path}";
        Restart = "always";
        RestartSec = "10s";
      };
    };
  })
  ];
}
