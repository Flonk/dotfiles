{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.core."t3os-scripts".enable = mkOption {
    type = types.bool;
    default = true;
  };

  config.t3os.bus.messages = {
    "t3os/rebuild/state" = {
      retain = true;
      summary = "A t3os rebuild, from start to finish.";
      data = {
        state = "running|done|failed";
        installation = "string";
        stage = "home-manager|nixos";
        started = "integer";
        seconds = "integer?";
        generation = "string?";
      };
      level = {
        by = "state";
        cases.failed = "error";
        default = "info";
      };
      text = {
        by = "state";
        cases = {
          running = "Rebuilding {installation}.";
          done = "Rebuilt {installation} in {seconds}s.";
          failed = "Rebuild failed in {stage} after {seconds}s.";
        };
      };
      detail = {
        by = "state";
        cases = {
          running = "{stage}";
          done = "[system generation {generation}]";
        };
      };
      icon = "";
      examples = [
        {
          data = {
            state = "running";
            installation = "flo-chonkler";
            stage = "home-manager";
            started = 1797700500;
          };
        }
        {
          data = {
            state = "done";
            installation = "flo-chonkler";
            stage = "nixos";
            started = 1797700500;
            seconds = 212;
            generation = "812";
          };
        }
        {
          data = {
            state = "failed";
            installation = "flo-chonkler";
            stage = "nixos";
            started = 1797700500;
            seconds = 95;
          };
        }
      ];
    };
  };
}
