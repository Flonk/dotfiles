{ lib, ... }:
{
  options.t3os.module.temp.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
  };
}
