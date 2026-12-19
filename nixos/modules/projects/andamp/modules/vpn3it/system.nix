{
  config,
  lib,
  pkgs,
  ...
}:
let
  adminUser = config.t3os.host.adminUser;
  ip = "${pkgs.iproute2}/bin/ip";
  pgrep = "${pkgs.procps}/bin/pgrep";
  pkill = "${pkgs.procps}/bin/pkill";
in
{
  config =
    lib.mkIf (config.t3os.module.projects.andamp.CEFKM || config.t3os.module.projects.andamp.CEIFRS)
      {
        sops = {
          secrets."vpn3itdnsmasq" = {
            path = "/etc/dnsmasq.d/vpn3it.conf";
            sopsFile = ./secrets/secrets.json;
          };
        };

        services.dnsmasq = {
          settings.conf-file = config.sops.secrets."vpn3itdnsmasq".path;
        };

        systemd.services.vpn3it-presleep = {
          description = "Drop the 3it VPN before suspend so no hung openconnect survives the resume";
          wantedBy = [ "sleep.target" ];
          before = [ "sleep.target" ];
          serviceConfig.Type = "oneshot";
          script = ''
            ${pgrep} -x openconnect >/dev/null || exit 0
            ${pkill} -SIGINT -x openconnect || true
            for _ in 1 2 3 4 5 6; do
              ${pgrep} -x openconnect >/dev/null || exit 0
              sleep 0.5
            done
            ${pkill} -SIGKILL -x openconnect || true
          '';
        };

        security.sudo.extraRules = lib.mkIf (adminUser != null) [
          {
            users = [ adminUser ];
            commands = [
              {
                command = "${ip} route del *";
                options = [ "NOPASSWD" ];
              }
              {
                command = "${ip} route replace *";
                options = [ "NOPASSWD" ];
              }
              {
                command = "${pkgs.openconnect}/bin/openconnect *";
                options = [ "NOPASSWD" ];
              }
              {
                command = "${pkill} -SIGINT openconnect";
                options = [ "NOPASSWD" ];
              }
              {
                command = "${pkill} -SIGKILL openconnect";
                options = [ "NOPASSWD" ];
              }
            ];
          }
        ];
      };
}
