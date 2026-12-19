{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.module.desktop.t3-desktop;
  s = config.lib.stylix.colors.withHashtag;
  border = config.t3os.module.desktop.stylix.accent;
  mon = config.t3os.host.primaryMonitor;
  fontFamily = config.stylix.fonts.monospace.name;
in
{
  imports = [
    ./t3-desktop-options.nix
    ./src/login/nixos.nix
    ./src/grub/nixos.nix
    ./src/plymouth/nixos.nix
    ./src/hyprland/nixos.nix
  ];

  config = lib.mkIf cfg.enable {
    programs.t3-desktop.hyprland.enable = true;

    programs.t3-desktop.theme = {
      bg_base = s.base00;
      bg_active = s.base01;
      accent = border;
      fg_primary = s.base05;
    };

    programs.t3-desktop.login = {
      enable = true;
      exec = "start-hyprland >/dev/null 2>&1";
      autologinUser = config.t3os.host.adminUser;
    };

    programs.t3-desktop.plymouth.enable = true;

    programs.t3-desktop.grub = {
      enable = true;

      resolution = {
        width = mon.width;
        height = mon.height;
      };

      font = {
        family = "Departure Mono";
        regular = "${pkgs.departure-mono}/share/fonts/otf/DepartureMono-Regular.otf";
        bold = "${pkgs.departure-mono}/share/fonts/otf/DepartureMono-Regular.otf";
      };
    };
  };
}
