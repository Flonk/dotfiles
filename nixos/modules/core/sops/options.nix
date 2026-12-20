{ lib, ... }:
let
  inherit (lib) mkOption types;
  step = types.submodule {
    options = {
      script = mkOption {
        type = types.nullOr types.path;
        default = null;
      };
      prompt = mkOption {
        type = types.nullOr types.str;
        default = null;
      };
    };
  };
in
{
  options.t3os.module.core.sops.enable = mkOption {
    type = types.bool;
    default = true;
  };

  options.t3os.secretsRegistry = mkOption {
    type = types.package;
    internal = true;
  };

  options.t3os.secrets = mkOption {
    default = { };
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            file = mkOption {
              type = types.path;
            };
            sops = mkOption {
              type = types.attrsOf types.anything;
              default = { };
            };
            rotate = mkOption {
              default = null;
              type = types.nullOr (
                types.submodule {
                  options = {
                    group = mkOption {
                      type = types.listOf types.str;
                      default = [ name ];
                    };
                    order = mkOption {
                      type = types.enum [
                        "deploy-then-revoke"
                        "revoke-then-deploy"
                        "none"
                      ];
                      default = "deploy-then-revoke";
                    };
                    new = mkOption {
                      type = step;
                    };
                    revoke = mkOption {
                      type = step;
                      default = { };
                    };
                  };
                }
              );
            };
          };
        }
      )
    );
  };

  config.t3os.bus.messages = {
    "t3os/secrets/+/started" = {
      examples = [
        {
          topic = "t3os/secrets/ntfy-token/started";
        }
      ];
      text = "Started rotating {topic.2}.";
      icon = "󰌆";
    };
    "t3os/secrets/+/failed" = {
      examples = [
        {
          topic = "t3os/secrets/ntfy-token/failed";
          data = {
            step = "push";
          };
        }
      ];
      level = "error";
      data.step = "string";
      text = "Rotating {topic.2} failed in step {step}.";
      icon = "󰌆";
    };
    "t3os/secrets/+/rotated" = {
      examples = [
        {
          topic = "t3os/secrets/ntfy-token/rotated";
        }
      ];
      text = "Rotated {topic.2}.";
      icon = "󰌆";
    };
  };
}
