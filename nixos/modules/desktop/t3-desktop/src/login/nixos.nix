{ config, lib, pkgs, ... }:
with lib;
let
  cfg = config.programs.t3-desktop.login;
  session = pkgs.writeShellScript "t3-desktop-session" ''
    exec ${cfg.exec}
  '';
  autologin = pkgs.writeShellScript "t3-desktop-autologin" ''
    export T3_DESKTOP_LOGIN_LOCK=1
    exec ${cfg.exec}
  '';
in
{
  config = mkIf cfg.enable {
    services.greetd = {
      enable = true;
      settings = {
        terminal.vt = 1;
        default_session = {
          command = "${pkgs.greetd}/bin/agreety --cmd ${session}";
          user = "greeter";
        };
      } // optionalAttrs (cfg.autologinUser != null) {
        initial_session = {
          command = "${autologin}";
          user = cfg.autologinUser;
        };
      };
    };

    systemd.services.greetd.serviceConfig = {
      Type = "idle";
      StandardInput = "tty";
      StandardOutput = "tty";
      StandardError = "journal";
      TTYReset = true;
      TTYVHangup = true;
      TTYVTDisallocate = true;
    };
  };
}
