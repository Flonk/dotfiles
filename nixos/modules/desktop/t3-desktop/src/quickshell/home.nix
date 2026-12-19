{ config, lib, pkgs, ... }:
with lib;
let
  cfg = config.programs.t3-desktop.quickshell;

  t3Pkgs = import ../../packages.nix {
    inherit pkgs;
    accent = config.programs.t3-desktop.stylix.accent;
    ground = config.programs.t3-desktop.stylix.ground;
  };

  quickshellConfigDir = pkgs.runCommand "t3-desktop-quickshell-shell" { } (''
    cp -r ${builtins.path { path = ./shell; name = "t3-desktop-quickshell-src"; }} $out
    chmod -R u+w $out
    cp ${t3Pkgs.chrome}/gradient.png ${t3Pkgs.chrome}/palette.json $out/chrome/
  ''
  + optionalString (config.programs.t3-desktop.wallpaper != null) ''
    cp ${config.programs.t3-desktop.wallpaper} $out/chrome/wallpaper
  '');

  spectrum = pkgs.callPackage ../spectrum { };

  themeJson =
    let
      c = config.lib.stylix.colors.withHashtag;
    in
    builtins.toJSON {
      fontSize = config.stylix.fonts.sizes.terminal;
      fontFamily = config.stylix.fonts.monospace.name;
      app100 = c.base00;
      app150 = c.base01;
      app200 = c.base02;
      app600 = c.base05;
      app700 = c.base03;
      app800 = c.base06;
      app900 = c.base07;
      wm800 = config.programs.t3-desktop.stylix.accent;
      ground = (builtins.fromJSON (builtins.readFile "${t3Pkgs.chrome}/palette.json")).ground;
      labelSize = config.programs.t3-desktop.label.size;
      labelTracking = config.programs.t3-desktop.label.tracking;
      error400 = c.base08;
      error600 = c.base09;
      success600 = c.base0B;
      twitch = config.programs.t3-desktop.twitch.enable;
      spectrum = "${spectrum}/bin/t3os-spectrum";
      spectrumTarget = config.programs.t3-desktop.spectrum.target;
    };

  launchScript = pkgs.writeShellScript "t3-desktop-quickshell-launch" ''
    if [ -z "''${XDG_RUNTIME_DIR:-}" ]; then
      export XDG_RUNTIME_DIR="/run/user/$(id -u)"
    fi
    : "''${WAYLAND_DISPLAY:?WAYLAND_DISPLAY missing}"
    export QML_IMPORT_PATH="${pkgs.qt6.qtmultimedia}/lib/qt-6/qml''${QML_IMPORT_PATH:+:$QML_IMPORT_PATH}"
    export QT_PLUGIN_PATH="${pkgs.qt6.qtmultimedia}/lib/qt-6/plugins''${QT_PLUGIN_PATH:+:$QT_PLUGIN_PATH}"
    for _ in $(seq 50); do
      if [ -S "''${XDG_RUNTIME_DIR}/''${WAYLAND_DISPLAY}" ]; then
        exec ${pkgs.quickshell}/bin/quickshell
      fi
      sleep 0.2
    done
    echo "wayland socket never appeared: ''${XDG_RUNTIME_DIR}/''${WAYLAND_DISPLAY}" >&2
    exit 1
  '';

in
{
  config = mkIf cfg.enable {
    xdg.configFile."quickshell".source = quickshellConfigDir;
    xdg.configFile."quickshell-theme.json".text = themeJson;

    home.packages = with pkgs; [
      brightnessctl
      departure-mono
      grim
      ibm-plex
      inotify-tools
      lm_sensors
      pipewire
      quickshell
    ];

    systemd.user.services.quickshell = {
      Unit = {
        Description = "t3-desktop quickshell bar";
        PartOf = [ "graphical-session.target" ];
        After = [ "graphical-session.target" ];
        StartLimitIntervalSec = 0;
        X-Restart-Triggers = [
          "${quickshellConfigDir}"
          "${builtins.hashString "sha256" themeJson}"
        ];
      };
      Service = {
        Type = "simple";
        ExecStart = "${launchScript}";
        Restart = "on-failure";
        RestartSec = 1;
        TimeoutStopSec = 10;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };
  };
}
