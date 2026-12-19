{
  config,
  lib,
  ...
}:
let
  g = config.programs.t3-desktop;
in
{
  config = lib.mkIf (g.foot.enable && config.programs.foot.enable) {
    programs.foot.settings = {
      bell.system = "no";
    }
    // lib.genAttrs [ "colors-dark" "colors-light" ] (_: {
      background = lib.mkForce "000000";
      alpha = lib.mkForce g.foot.alpha;
    });
  };
}
