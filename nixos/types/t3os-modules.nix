{
  imports = [
    ../modules/ai/claude-code/options.nix
    ../modules/ai/copilot-cli/options.nix
    ../modules/ai/pi/options.nix
    ../modules/ai/agents/options.nix
    ../modules/ai/herdr/options.nix

    ../modules/assorted/avahi/options.nix

    ../modules/core/bitwarden/options.nix
    ../modules/core/direnv/options.nix
    ../modules/core/eventbus/options.nix
    ../modules/core/git/options.nix
    ../modules/core/keyring/options.nix
    ../modules/core/t3os-scripts/options.nix
    ../modules/core/sops/options.nix
    ../modules/core/ssh/options.nix
    ../modules/core/zsh/options.nix

    ../modules/temp/options.nix

    ../modules/desktop/alacritty/options.nix
    ../modules/desktop/audio/options.nix
    ../modules/desktop/chinese/options.nix
    ../modules/desktop/csvlens/options.nix
    ../modules/desktop/fastfetch/options.nix
    ../modules/desktop/foot/options.nix
    ../modules/desktop/google-chrome/options.nix
    ../modules/desktop/hyprland/options.nix
    ../modules/desktop/i18n/options.nix
    ../modules/desktop/mazama/options.nix
    ../modules/desktop/qutebrowser/options.nix
    ../modules/desktop/t3-desktop/options.nix
    ../modules/desktop/stylix/options.nix
    ../modules/desktop/vicinae/options.nix
    ../modules/desktop/askpass/options.nix
    ../modules/desktop/vicinae-bitwarden/options.nix

    ../modules/development/dnsmasq/options.nix
    ../modules/development/gh/options.nix
    ../modules/development/lean/options.nix
    ../modules/development/obsidian/options.nix
    ../modules/development/qemu/options.nix
    ../modules/development/vscode/options.nix
    ../modules/development/zed-editor/options.nix

    ../modules/leisure/minecraft/options.nix
    ../modules/leisure/lutris/options.nix
    ../modules/leisure/obs-studio/options.nix
    ../modules/leisure/artcraft/options.nix
    ../modules/leisure/spotify/options.nix
    ../modules/leisure/twitch/options.nix
    ../modules/leisure/reaper/options.nix

    ../modules/os/ipu6/options.nix
    ../modules/os/memory-pressure/options.nix
    ../modules/os/network-scripts/options.nix
    ../modules/os/powersaver/options.nix

    ../modules/projects/andamp/options.nix
    ../modules/projects/personal/options.nix
  ];
}
