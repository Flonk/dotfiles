{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.ai.herdr.enable = mkOption {
    type = types.bool;
    default = false;
  };
}
