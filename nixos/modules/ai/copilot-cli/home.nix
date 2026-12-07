{
  pkgs,
  config,
  lib,
  ...
}:
let
  wrapFlag = "--add-flag --no-auto-update";
  copilot = pkgs.github-copilot-cli.overrideAttrs (old: {
    postInstall =
      assert lib.assertMsg (lib.hasInfix wrapFlag old.postInstall)
        "github-copilot-cli wrapper changed upstream, cannot add --argv0";
      builtins.replaceStrings [ wrapFlag ] [ "${wrapFlag} --argv0 copilot" ] old.postInstall;
  });
in
{
  config = lib.mkIf config.t3os.module.ai."copilot-cli".enable {
    home.packages = [ copilot ];

    programs.zsh.shellAliases.co = "copilot";
  };
}
