{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  toml = pkgs.formats.toml { };
  herdr = inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  config = lib.mkIf config.t3os.module.ai.herdr.enable {
    home.packages = [ herdr ];

    home.activation.herdrReloadConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
      if [ -S "$HOME/.config/herdr/herdr.sock" ]; then
        run ${herdr}/bin/herdr server reload-config >/dev/null 2>&1 || true
      fi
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

    xdg.configFile."herdr/config.toml" = {
      force = true;
      source = toml.generate "herdr-config.toml" {
        onboarding = false;
        terminal.default_shell = "${pkgs.zsh}/bin/zsh";
        ui = {
          status_indicators = "dots";
          toast.delivery = "off";
          sound.enabled = false;
        };
        theme = {
          name = "one-dark";
          auto_switch = false;
        };
      };
    };
  };
}
