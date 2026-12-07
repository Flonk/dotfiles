{
  pkgs,
  config,
  lib,
  inputs,
  ...
}:
let
  toml = pkgs.formats.toml { };
in
{
  config = lib.mkIf config.t3os.module.ai.herdr.enable {
    home.packages = [ inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default ];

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
