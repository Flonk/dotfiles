{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.leisure.reaper = {
    enable = mkOption {
      type = types.bool;
      default = false;
    };
    mcp.enable = mkOption {
      type = types.bool;
      default = true;
    };
  };
}
