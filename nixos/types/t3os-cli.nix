{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os = {
    cli = {
      devPackage = mkOption {
        type = types.package;
        internal = true;
        description = "The t3os dispatcher with the TUI taken from $T3OS_TUI, built by `t3os dev`";
      };

      aliases = mkOption {
        type = types.attrsOf types.lines;
        default = { };
        example = {
          help = "exec t3os agent attach t3os";
        };
        description = "Global commands put on PATH: name -> bash script body, arguments in \"$@\".";
      };

      fzfThemeArgs = mkOption {
        type = types.str;
        default = "";
        description = "Common fzf theme args (style + colors) set by t3os-scripts module";
      };

      scripts = mkOption {
        type = types.listOf (
          types.submodule {
            options = {
              command = mkOption {
                type = types.listOf types.str;
                description = "Command path, e.g. ['fingerprint' 'enroll'] becomes `t3os fingerprint enroll`";
              };
              title = mkOption {
                type = types.str;
                description = "Human-readable title shown in the t3os TUI and --help";
              };
              script = mkOption {
                type = types.path;
                description = "Path to the script file (.sh)";
              };
              usage = mkOption {
                type = types.str;
                default = "";
                description = "Usage description shown in the t3os TUI detail pane";
              };
              pinned = mkOption {
                type = types.bool;
                default = false;
                description = "Pin the command to the top of the t3os TUI tree";
              };
              bare = mkOption {
                type = types.bool;
                default = false;
                description = "With preview: show only the command output in the detail pane, no banner or usage";
              };
              preview = mkOption {
                type = types.bool;
                default = false;
                description = "Run the command when it is selected in the t3os TUI (pinned ones right at start) and show its output in the detail pane instead of the usage text; it must be quick and side-effect free";
              };
            };
          }
        );
        default = [ ];
        description = "Scripts registered by modules, collected into the t3os CLI";
      };

      updaters = mkOption {
        type = types.listOf (
          types.submodule {
            options = {
              name = mkOption {
                type = types.str;
                description = "Name shown while `t3os upgrade` runs this updater";
              };
              script = mkOption {
                type = types.path;
                description = "Script that bumps pinned versions in the repo; runs with T3OS_REPO set to the dotfiles checkout";
              };
            };
          }
        );
        default = [ ];
        description = "Updaters registered by modules, run by `t3os upgrade` after `nix flake update`";
      };
    };
  };
}
