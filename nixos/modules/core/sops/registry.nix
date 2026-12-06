{
  pkgs,
  lib,
  config,
  kind,
}:
let
  step = s: {
    script = if s.script == null then null else toString s.script;
    inherit (s) prompt;
  };
in
pkgs.writeText "t3os-secrets-${kind}.json" (
  builtins.toJSON {
    inherit kind;
    inherit (config.t3os.whoami) host;
    installation = if kind == "home" then config.t3os.whoami.installation else null;
    paths = lib.mapAttrs (_: s: s.path) config.sops.secrets;
    restarts = lib.filterAttrs (_: u: u != [ ]) (lib.mapAttrs (_: s: s.restartUnits or [ ]) config.sops.secrets);
    secrets = lib.mapAttrs (name: s: {
      file = lib.removePrefix "./" (lib.path.removePrefix ../../.. s.file);
      rotate =
        if s.rotate == null then
          null
        else
          {
            inherit (s.rotate) group order;
            new = step s.rotate.new;
            revoke = step s.rotate.revoke;
          };
    }) config.t3os.secrets;
  }
)
