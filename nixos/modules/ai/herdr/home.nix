{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  herdr = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
  t3 = config.programs ? t3-desktop && config.programs.t3-desktop.palette != null;
  fallbackPalette = pkgs.writeText "herdr-palette.json" (
    builtins.toJSON {
      accent = "#ff9624";
      ground = "#120d08";
      base00 = "#0b0e14";
      base01 = "#131721";
      base02 = "#202229";
      base03 = "#3e4b59";
      base04 = "#bfbdb6";
      base05 = "#e6e1cf";
      base06 = "#ece8db";
      base07 = "#f2f0e7";
      base08 = "#f07178";
      base09 = "#ff8f40";
      base0A = "#ffb454";
      base0B = "#aad94c";
      base0C = "#95e6cb";
      base0D = "#59c2ff";
      base0E = "#d2a6ff";
      base0F = "#e6b450";
    }
  );
  render = pkgs.writeShellApplication {
    name = "t3os-herdr-config";
    runtimeInputs = [
      herdr
      pkgs.jq
      pkgs.gnused
      pkgs.coreutils
    ];
    runtimeEnv = {
      HERDR_TEMPLATE = ./config.toml;
      HERDR_FALLBACK_PALETTE = fallbackPalette;
      HERDR_SHELL = "${pkgs.zsh}/bin/zsh";
      HERDR_RESUME_AGENTS = lib.boolToString config.t3os.module.ai.herdr.resumeAgents;
      T3OS_PALETTE = if t3 then config.programs.t3-desktop.palette else "";
    };
    text = builtins.readFile ./render.sh;
  };
in
{
  config = lib.mkIf config.t3os.module.ai.herdr.enable (
    lib.mkMerge [
      {
        home.packages = [
          herdr
          render
        ];

        home.activation.herdrConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          run ${render}/bin/t3os-herdr-config >/dev/null 2>&1 || true
        '';

        home.activation.herdrCopilotIntegration = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          if [ -d "$HOME/.copilot" ]; then
            run ${herdr}/bin/herdr integration install copilot >/dev/null
            run ${pkgs.gnused}/bin/sed -i \
              -e 's|command -v python3 |command -v ${pkgs.python3}/bin/python3 |' \
              -e 's|^\(HERDR_HOOK_INPUT_FILE="$hook_input_file"\) python3 -|\1 ${pkgs.python3}/bin/python3 -|' \
              "$HOME/.copilot/hooks/herdr-agent-state.sh"
          fi
        '';

        home.activation.herdrClaudeIntegration = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          if [ -d "$HOME/.claude" ]; then
            run ${herdr}/bin/herdr integration install claude >/dev/null
            run ${pkgs.gnused}/bin/sed -i \
              -e 's|command -v python3 |command -v ${pkgs.python3}/bin/python3 |' \
              -e 's|" python3 - <<|" ${pkgs.python3}/bin/python3 - <<|' \
              "$HOME/.claude/hooks/herdr-agent-state.sh"
          fi
        '';
      }
      (lib.mkIf t3 {
        t3os.bus.listeners.herdr-theme = {
          topic = "t3os/theme/changed";
          script = "${render}/bin/t3os-herdr-config";
        };
      })
    ]
  );
}
