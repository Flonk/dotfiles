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
    ./src/mako/home.nix
    ./src/qutebrowser/home.nix
    ./src/quickshell/home.nix
    ./src/starship/home.nix
    ./src/vicinae/home.nix
  ];

  config = lib.mkIf config.t3os.module.desktop.t3-desktop.enable {
    programs.t3-desktop.quickshell.enable = true;
    programs.t3-desktop.hyprland.enable = true;

    home.packages = [ bar ];

    t3os.cli.scripts = map (d: {
      command = [ "settings" "bar" d.name ];
      inherit (d) title usage;
      script = pkgs.writeShellScript "bar-${d.name}.sh" ''
        exec ${bar}/bin/t3os-bar ${d.name} "$@"
      '';
    }) barCommands;
  };
}
