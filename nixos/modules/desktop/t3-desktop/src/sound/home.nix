{
  config,
  lib,
  pkgs,
  ...
}:
let
  sounds = {
    login = "chords";
    notification = "notification";
    attention = "attention";
    error = "error";
    screenshot = "screenshot";
    volume-tick = "volume-tick";
    device-in = "device-in";
    device-out = "device-out";
  };

  soundDir = pkgs.runCommand "t3-sounds" { } ''
    mkdir -p $out
    ${lib.concatStrings (lib.mapAttrsToList (name: file: ''
      cp ${./export + "/${file}.wav"} $out/${name}.wav
    '') sounds)}
  '';

  t3sound = pkgs.writeShellApplication {
    name = "t3os-sound";
    runtimeInputs = with pkgs; [
      pipewire
      mosquitto
      jq
      (import ../../../../core/eventbus/t3cron/package.nix { inherit pkgs; })
      systemd
      coreutils
    ];
    text = ''
      export T3_SOUND_DIR=''${T3_SOUND_DIR:-${soundDir}}
      export T3_SOUND_VOLUME=''${T3_SOUND_VOLUME:-${toString config.programs.t3-desktop.sound.volume}}
      ${builtins.readFile ./sound.sh}
    '';
  };
in
{
  config = lib.mkIf (config.programs.t3-desktop.hyprland.enable && config.programs.t3-desktop.sound.enable) {
    home.packages = [ t3sound ];

    systemd.user.services.t3-sound = {
      Unit = {
        Description = "T3 desktop sounds for bus, device and agent events";
        After = [ "graphical-session.target" ];
        PartOf = [ "graphical-session.target" ];
      };
      Service = {
        ExecStart = "${t3sound}/bin/t3os-sound daemon";
        Restart = "always";
        RestartSec = 3;
      };
      Install.WantedBy = [ "graphical-session.target" ];
    };

    t3os.cli.scripts = [
      {
        command = [ "settings" "sound" "play" ];
        title = "Play a desktop sound";
        script = pkgs.writeShellScript "sound-play.sh" ''exec ${t3sound}/bin/t3os-sound play "$@"'';
        usage = "Plays one of the t3 desktop sounds: login, notification, attention, error, screenshot, volume-tick, device-in, device-out. Example: t3os settings sound play attention";
      }
      {
        command = [ "settings" "sound" "mute" ];
        title = "Mute or unmute desktop sounds";
        script = pkgs.writeShellScript "sound-mute.sh" ''exec ${t3sound}/bin/t3os-sound mute "$@"'';
        usage = "on, off or toggle (the default). Silences every t3 desktop sound without touching the system volume. Example: t3os settings sound mute on";
      }
    ];
  };
}
