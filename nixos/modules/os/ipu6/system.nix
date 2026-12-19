{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.t3os.module.os.ipu6;
  t3cam = import ./package.nix {
    inherit pkgs;
    platform = cfg.platform;
    accent = config.t3os.module.desktop.stylix.accent;
  };
  loopback = config.boot.kernelPackages.v4l2loopback;
  dev = 60;
  prestart = pkgs.writeShellScript "t3cam-prestart" ''
    set -u
    export PATH=${lib.makeBinPath [ pkgs.kmod loopback.bin pkgs.coreutils ]}
    if [ -e /run/t3cam/reset-drivers ]; then
      echo "reloading camera drivers"
      modprobe -r intel_ipu6_isys intel_ipu6_psys || true
      modprobe -r ov08x40 || true
      modprobe ov08x40 || true
      modprobe intel_ipu6_isys || true
      modprobe intel_ipu6_psys || true
    fi
    rm -f /run/t3cam/reset /run/t3cam/reset-drivers
    if [ -e /dev/video${toString dev} ]; then
      v4l2loopback-ctl delete ${toString dev} || echo "video${toString dev} is in use, reusing it"
    fi
    v4l2loopback-ctl add --name "Intel MIPI Camera" --exclusive-caps=1 --buffers 8 ${toString dev} || [ $? -eq 17 ]
  '';
in
{
  config = lib.mkIf cfg.enable {
    t3os.bus.messages = {
      "webcam/state" = {
        kind = "state";
        summary = "The t3cam relay.";
        value = "JSON {mode, state, consumers, live_since, failures, last_error, device}";
      };
      "webcam/live" = {
        data.consumers = "integer";
        text = "Webcam is live.";
        detail = "[{consumers} {consumers|plural:viewer}{consumers?}]";
        icon = "󰕧";
      };
      "webcam/off" = {
        text = "Webcam turned off.";
        icon = "󰕧";
      };
      "webcam/mode" = {
        data.mode = "string";
        text = "Webcam set to {mode}.";
        icon = "󰕧";
      };
      "webcam/reset" = {
        level = "warn";
        data.drivers = "boolean";
        text = "Webcam relay resetting[ with driver reload{drivers?}].";
        icon = "󰕧";
      };
      "webcam/failed" = {
        level = {
          by = "stuck";
          cases.true = "error";
          default = "warn";
        };
        data = {
          reason = "string";
          failures = "integer?";
          delay = "integer?";
          stuck = "boolean";
        };
        text = "Webcam failed ({reason})[, retrying in {delay}s{delay?}].[ Run `t3os settings webcam reset` if it stays stuck.{stuck?}]";
        icon = "󰕧";
      };
    };

    hardware.ipu6 = {
      enable = true;
      platform = cfg.platform;
      videoDeviceNumber = dev;
    };

    services.v4l2-relayd.instances.ipu6.enable = false;
    systemd.services.v4l2-relayd-ipu6.enable = false;

    boot.kernelModules = [ "intel_cvs" "v4l2loopback" ];
    boot.extraModulePackages = [ loopback ];
    boot.extraModprobeConfig = "options v4l2loopback devices=0";

    nixpkgs.overlays = [
      (final: prev: {
        ipu6epmtl-camera-hal = prev.ipu6epmtl-camera-hal.overrideAttrs (old: {
          patches = (old.patches or [ ]) ++ [ ./hal-ov08x40-cvs.patch ];
        });
      })
    ];

    environment.systemPackages = [ t3cam.cli ];

    systemd.services.t3cam = {
      description = "T3 webcam relay";
      wantedBy = [ "multi-user.target" ];
      after = [
        "modprobe@v4l2loopback.service"
        "systemd-logind.service"
      ];
      startLimitIntervalSec = 0;
      environment = t3cam.environment;
      serviceConfig = {
        ExecStartPre = [
          "-${pkgs.util-linux}/bin/ipcrm -M 0x0043414d"
          prestart
        ];
        ExecStart = t3cam.daemon;
        RuntimeDirectory = "t3cam";
        RuntimeDirectoryPreserve = true;
        StateDirectory = "t3cam";
        Restart = "always";
        RestartSec = 2;
        TimeoutStopSec = "1s";
        KillSignal = "SIGKILL";
      };
    };
  };
}
