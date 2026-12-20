{
  config,
  lib,
  pkgs,
  ...
}:
let
  bar = pkgs.writeShellApplication {
    name = "t3os-bar";
    runtimeInputs = with pkgs; [ config.wayland.windowManager.hyprland.finalPackage jq quickshell foot util-linux coreutils ];
    text = builtins.readFile ./bar.sh;
  };
  accent = pkgs.writeShellApplication {
    name = "t3os-accent";
    runtimeInputs = with pkgs; [ quickshell ];
    text = builtins.readFile ./accent.sh;
  };
  accentSync = pkgs.writeShellApplication {
    name = "t3os-accent-sync";
    runtimeInputs = with pkgs; [ coreutils gnused gnugrep procps (import ../../core/eventbus/t3cron/package.nix { inherit pkgs; }) ];
    runtimeEnv = {
      T3OS_NIX_ACCENT = config.programs.t3-desktop.stylix.accent;
    };
    text = builtins.readFile ./accent-sync.sh;
  };
  barCommands = [
    { name = "mode"; title = "Switch between the normal and the twitch bar"; usage = "auto shows the twitch bar while you are live or previewing a stream in the recorder and the normal bar otherwise; normal and twitch pin one; toggle flips it. Without an argument it prints the current mode. Example: t3os settings bar mode twitch"; }
    { name = "tab"; title = "Pick what the twitch bar's slot shows"; usage = "chat shows a terminal with t3os twitch chat, term a plain terminal, mixer volume faders for the mic, system audio and Spotify. Switching tabs keeps both terminals running; leaving the twitch bar closes them. Example: t3os settings bar tab term"; }
    { name = "status"; title = "Show the bar mode and tab"; usage = "Prints the mode (auto, normal, twitch), which bar is showing, the twitch bar's tab and whether a stream is live."; }
  ];
in
{
  imports = [
    ./t3-desktop-options.nix
    ./stylix.nix
    ./src/hyprland/home.nix
    ./src/i18n/home.nix
    ./src/fastfetch/home.nix
    ./src/foot/home.nix
    ./src/sound/home.nix
    ./src/qutebrowser/home.nix
    ./src/quickshell/home.nix
    ./src/starship/home.nix
    ./src/vicinae/home.nix
  ];

  config = lib.mkIf config.t3os.module.desktop.t3-desktop.enable {
    programs.t3-desktop.quickshell.enable = true;
    programs.t3-desktop.hyprland.enable = true;

    home.packages = [ bar accentSync ];

    programs.t3-desktop.retheme = pkgs.writeShellScript "t3os-retheme" ''
      export T3OS_BAKE=${./dev/bake-chrome.py}
      export T3OS_SCHEME_BASE=${pkgs.base16-schemes}/share/themes/${config.programs.t3-desktop.stylix.scheme}.yaml
      export T3OS_SCHEME_NIX=${toString config.stylix.base16Scheme}
      exec ${pkgs.python3.withPackages (p: [ p.numpy p.pillow ])}/bin/python3 -I ${./accent-editors.py} "$1"
    '';

    programs.t3-desktop.palette = pkgs.writeShellScript "t3os-palette" ''
      export T3OS_BAKE=${./dev/bake-chrome.py}
      export T3OS_SCHEME_BASE=${pkgs.base16-schemes}/share/themes/${config.programs.t3-desktop.stylix.scheme}.yaml
      export T3OS_ACCENT_SCHEME=${if config.programs.t3-desktop.stylix.accentScheme then "1" else "0"}
      export T3OS_NIX_ACCENT=${config.programs.t3-desktop.stylix.accent}
      export T3OS_GROUND=${toString config.programs.t3-desktop.stylix.ground}
      exec ${pkgs.python3.withPackages (p: [ p.numpy p.pillow ])}/bin/python3 -I ${./palette.py}
    '';

    programs.zsh.initContent = lib.mkAfter ''
      [ -r "''${XDG_CACHE_HOME:-$HOME/.cache}/t3os/starship.toml" ] && export STARSHIP_CONFIG="''${XDG_CACHE_HOME:-$HOME/.cache}/t3os/starship.toml"
    '';

    t3os.cli.scripts = map (d: {
      command = [ "settings" "bar" d.name ];
      inherit (d) title usage;
      script = pkgs.writeShellScript "bar-${d.name}.sh" ''
        exec ${bar}/bin/t3os-bar ${d.name} "$@"
      '';
    }) barCommands ++ [{
      command = [ "settings" "accent" ];
      title = "Try an accent colour live";
      usage = "Recolours the bar, the haze wallpaper, window borders, hy3 tabs, qutebrowser, the shell prompt, vicinae and the t3os CLI right away, and keeps it across restarts. The terminal colour scheme keeps the accent from the nix config until a rebuild. reset goes back to the nix accent; without an argument it prints the current one. Example: t3os settings accent #f25a24";
      script = "${accent}/bin/t3os-accent";
    }];
  };
}
