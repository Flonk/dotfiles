{ lib, config, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.whoami = {
    host = mkOption {
      type = types.str;
      description = "The hostname of this machine";
    };

    user = mkOption {
      type = types.str;
      description = "The username for this configuration";
    };

    suffix = mkOption {
      type = types.str;
      default = (lib.importJSON ../.registry.json).${config.t3os.whoami.installation}.suffix or "";
      description = "Short host tag appended to names that must be unique across hosts, e.g. agents (name-suffix). Empty on the main machine.";
    };

    installation = mkOption {
      type = types.str;
      description = "The installation identifier (e.g. flo-chonkler)";
    };
  };
}
