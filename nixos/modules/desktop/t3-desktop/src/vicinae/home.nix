{
  pkgs,
  config,
  lib,
  ...
}:
let
  capsFont = pkgs.runCommand "departure-mono-caps" { nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.fonttools ])) ]; } ''
    mkdir -p $out/share/fonts/otf
    python3 ${./caps.py} ${pkgs.departure-mono}/share/fonts/otf/DepartureMono-Regular.otf $out/share/fonts/otf/DepartureMonoCaps-Regular.otf
  '';
in
{
  config =
    lib.mkIf (config.programs.t3-desktop.hyprland.enable && config.programs.t3-desktop.vicinae.enable)
      {
        home.packages = [ capsFont ];

        programs.vicinae = {
          enable = true;
          package = pkgs.vicinae;

          systemd = {
            enable = true;
            autoStart = true;
            target = "graphical-session.target";
          };
        };

        programs.vicinae.settings = {
          font = {
            rendering = "native";
            normal = {
              family = lib.mkForce "Departure Mono Caps";
              size = lib.mkForce 8.25;
            };
          };
          launcher_window = {
            opacity = lib.mkForce 1;
            material = "none";
            blur.enabled = false;
            rounding = 0;
            client_side_decorations = {
              enabled = true;
              border_width = 4;
              shadow_size = 0;
            };
          };
          theme = {
            dark.name = lib.mkForce "t3os";
            light.name = lib.mkForce "t3os";
          };
        };

        systemd.user.services.vicinae.Service.UnsetEnvironment = [ "QT_QPA_PLATFORMTHEME" ];

        wayland.windowManager.hyprland.settings.layer_rule = [
          {
            match.namespace = "vicinae";
            dim_around = true;
          }
        ];

        wayland.windowManager.hyprland.extraConfig = ''
          hl.bind(mainMod .. " + SPACE", hl.dsp.exec_cmd("vicinae open"))
          hl.bind("MOD3 + period", hl.dsp.exec_cmd("xdg-open vicinae://launch/core/search-emojis"))
        '';
      };
}
