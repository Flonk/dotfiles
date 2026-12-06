{
  config,
  lib,
  pkgs,
  ...
}:
{
  config = {
    sops.secrets = lib.mapAttrs (_: s: { sopsFile = s.file; } // s.sops) config.t3os.secrets;
    t3os.secretsRegistry = import ./registry.nix {
      inherit pkgs lib config;
      kind = "system";
    };
  };
}
