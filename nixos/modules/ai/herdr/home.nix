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
