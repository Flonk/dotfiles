{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.os.ipu6 = {
    enable = mkOption {
      type = types.bool;
      default = false;
    };
    platform = mkOption {
      type = types.enum [
        "ipu6"
        "ipu6ep"
        "ipu6epmtl"
      ];
      default = "ipu6epmtl";
      description = "IPU6 platform variant: ipu6 (Tiger Lake), ipu6ep (Alder/Raptor Lake), ipu6epmtl (Meteor Lake)";
    };
  };

  config.t3os.bus.messages = {
    "t3os/webcam/state" = {
      retain = true;
      summary = "The t3cam relay.";
      data = {
        mode = "auto|on|off";
        state = "off|warming|live|stopping|failed|stuck|resetting";
        consumers = "integer";
        live_since = "string?";
        failures = "integer";
        last_error = "string?";
        retry_in = "integer?";
        drivers = "boolean?";
        device = "string";
      };
      level = {
        by = "state";
        cases = {
          failed = "warn";
          resetting = "warn";
          stuck = "error";
        };
        default = "info";
      };
      text = {
        by = "state";
        cases = {
          off = "Webcam is off.";
          warming = "Webcam is warming up.";
          live = "Webcam is live.";
          stopping = "Webcam is stopping.";
          failed = "Webcam failed[, retrying in {retry_in}s{retry_in?}].";
          stuck = "Webcam is stuck.";
          resetting = "Webcam relay resetting[ with driver reload{drivers?}].";
        };
      };
      detail = {
        by = "state";
        cases = {
          failed = "{last_error}[ ({failures} {failures|plural:failure})]";
          stuck = "{last_error}. Run `t3os settings webcam reset`.";
          resetting = "{mode} mode";
        };
        default = "{mode} mode[, {consumers} {consumers|plural:viewer}{consumers?}]";
      };
      icon = "󰕧";
      examples = [
        {
          data = {
            mode = "auto";
            state = "live";
            consumers = 1;
            live_since = "2026-12-20T10:15:00+01:00";
            failures = 0;
            device = "/dev/video60";
          };
        }
        {
          data = {
            mode = "auto";
            state = "off";
            consumers = 0;
            failures = 0;
            device = "/dev/video60";
          };
        }
        {
          data = {
            mode = "on";
            state = "failed";
            consumers = 1;
            failures = 1;
            last_error = "no frames after warmup timeout";
            retry_in = 2;
            device = "/dev/video60";
          };
        }
        {
          data = {
            mode = "on";
            state = "stuck";
            consumers = 1;
            failures = 3;
            last_error = "stream stalled";
            retry_in = 30;
            device = "/dev/video60";
          };
        }
        {
          data = {
            mode = "auto";
            state = "resetting";
            consumers = 0;
            failures = 0;
            drivers = true;
            device = "/dev/video60";
          };
        }
      ];
    };
  };
}
