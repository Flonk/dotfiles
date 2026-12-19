{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.host.ssh.knock;
  serverConf = pkgs.writeText "fwknopd.conf" ''
    PCAP_INTF ${cfg.interface};
  '';
in
{
  config = lib.mkIf cfg.enable {
    t3os.secrets.fwknop-key = {
      file = ./secrets/fwknop.json;
      rotate = {
        group = [
          "fwknop-key"
          "fwknop-hmac"
        ];
        order = "none";
        new.script = pkgs.writeShellScript "fwknop-new" ''
          ${pkgs.jq}/bin/jq -nc \
            --arg key "$(${pkgs.coreutils}/bin/head -c 32 /dev/urandom | ${pkgs.coreutils}/bin/base64 -w0)" \
            --arg hmac "$(${pkgs.coreutils}/bin/head -c 64 /dev/urandom | ${pkgs.coreutils}/bin/base64 -w0)" \
            '{"fwknop-key": $key, "fwknop-hmac": $hmac}'
        '';
      };
    };
    t3os.secrets.fwknop-hmac.file = ./secrets/fwknop.json;

    sops.templates."fwknop-access.conf".restartUnits = [ "fwknopd.service" ];
    sops.templates."fwknop-access.conf".content = ''
      SOURCE ANY
      KEY_BASE64 ${config.sops.placeholder.fwknop-key}
      HMAC_KEY_BASE64 ${config.sops.placeholder.fwknop-hmac}
      OPEN_PORTS tcp/22
      FW_ACCESS_TIMEOUT 30
    '';

    services.openssh.openFirewall = false;

    systemd.services.fwknopd = {
      description = "fwknop single packet authorization";
      wantedBy = [ "multi-user.target" ];
      wants = [ "network-online.target" ];
      after = [
        "network-online.target"
        "firewall.service"
      ];
      restartTriggers = [ config.sops.templates."fwknop-access.conf".file ];
      path = [ pkgs.iptables ];
      serviceConfig = {
        ExecStart = "${pkgs.fwknop}/bin/fwknopd -f -c ${serverConf} -a ${
          config.sops.templates."fwknop-access.conf".path
        }";
        Restart = "always";
        RestartSec = 5;
        RuntimeDirectory = "fwknop";
      };
    };
  };
}
