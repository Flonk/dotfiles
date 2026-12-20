{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.ai.herdr = {
    enable = mkOption {
      type = types.bool;
      default = false;
    };
    resumeAgents = mkOption {
      type = types.bool;
      default = true;
      description = "Let herdr restart the agents it saw after a server restart; off where agents are launched by their own services";
    };
  };
}
