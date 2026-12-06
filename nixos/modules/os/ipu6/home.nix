{
  config,
  lib,
  pkgs,
  ...
}:
let
  t3cam = (import ./package.nix {
    inherit pkgs;
    platform = config.t3os.module.os.ipu6.platform;
    accent = config.t3os.module.desktop.stylix.accent;
  }).cli;
  cam = "${t3cam}/bin/t3cam";
  webcam = action: title: usage: script: {
    command = [ "settings" "webcam" action ];
    inherit title usage;
    script = pkgs.writeShellScript "webcam-${action}.sh" script;
  };
in
{
  config = lib.mkIf config.t3os.module.os.ipu6.enable {
    t3os.cli.scripts = [
      (webcam "status" "Show the webcam state"
        "Mode (auto/on/off), camera state (off/warming/live/failed), how many apps are watching /dev/video60 and the last error, from the t3cam relay."
        ''
          ${cam} status || systemctl status t3cam.service --no-pager -n 15
        '')
      (webcam "on" "Keep the webcam on"
        "Warms the camera and keeps it live until `off` or `auto`, whether or not an app is watching. Apps see the T3 splash while it warms up."
        ''
          exec ${cam} mode on
        '')
      (webcam "off" "Turn the webcam off"
        "Privacy mode: the camera stays off and every app sees the T3 `camera off` splash, even if it asks for the camera. Persists across reboots until `auto` or `on`."
        ''
          exec ${cam} mode off
        '')
      (webcam "auto" "Let apps wake the webcam"
        "Default mode: the camera warms when an app opens /dev/video60 and turns off 5 s after the last one closes. Warmup is never interrupted; start/stop is serialized by the relay."
        ''
          exec ${cam} mode auto
        '')
      (webcam "restart" "Restart the webcam stream"
        "Stops and restarts the camera stream inside the relay (after any warmup in progress finishes). Use when the picture freezes; no sudo, apps keep their handle."
        ''
          exec ${cam} cycle
        '')
      (webcam "reset" "Reset the webcam relay"
        "Full recovery when restart is not enough: stops quickshell so nothing holds /dev/video60, restarts t3cam (which recreates the loopback device), then brings quickshell back. Pass --drivers to also reload the IPU6/ov08x40 kernel drivers."
        ''
          set -u
          arg=""
          [ "''${1:-}" = "--drivers" ] && arg=drivers
          qs=0
          if systemctl --user is-active --quiet quickshell.service; then
            qs=1
            systemctl --user stop quickshell.service
          fi
          ${cam} reset $arg || true
          for _ in $(seq 1 40); do
            sleep 0.5
            ${cam} status >/dev/null 2>&1 && break
          done
          [ "$qs" = 1 ] && systemctl --user start quickshell.service
          ${cam} status
        '')
      (webcam "snap" "Save a webcam frame"
        "Opens the camera like an app would, waits for it to warm up and saves the latest frame to ~/Pictures/Screenshots/webcam-<time>.png, then prints the path. Pass seconds to wait (default 6)."
        ''
          set -eu
          dir="$HOME/Pictures/Screenshots"
          mkdir -p "$dir"
          out="$dir/webcam-$(date +%Y-%m-%d_%H-%M-%S).png"
          timeout -s INT "''${1:-6}" ${pkgs.ffmpeg-headless}/bin/ffmpeg -loglevel error -y -f v4l2 -i /dev/video60 -update 1 "$out" || true
          [ -s "$out" ] && echo "$out"
        '')
      (webcam "log" "Follow the webcam relay log"
        "Follows the t3cam journal: state changes, consumer counts and camera errors."
        ''
          exec journalctl -u t3cam.service -f -n 30
        '')
    ];
  };
}
