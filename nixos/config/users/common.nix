{ pkgs, ... }:
{
  news.display = "silent";

  home.packages = with pkgs; [
    nixfmt
  ];

  imports = [
    ../../modules/core/bitwarden/home.nix
    ../../modules/temp/home.nix
    ../../modules/core/direnv/home.nix
    ../../modules/core/eventbus/home.nix
    ../../modules/core/git/home.nix
    ../../modules/core/keyring/home.nix
    ../../modules/core/t3os-scripts/home.nix
    ../../modules/core/sops/home.nix
    ../../modules/core/ssh/home.nix
    ../../modules/core/zsh/home.nix
    ../../modules/ai/claude-code/home.nix
    ../../modules/ai/copilot-cli/home.nix
    ../../modules/ai/pi/home.nix
    ../../modules/ai/agents/home.nix
    ../../modules/ai/herdr/home.nix

    ../../modules/development/gh/home.nix
    ../../modules/development/lean/home.nix
    ../../modules/development/obsidian/home.nix
    ../../modules/development/vscode/home.nix
    ../../modules/development/zed-editor/home.nix
    ../../modules/desktop/alacritty/home.nix
    ../../modules/desktop/chinese/home.nix
    ../../modules/desktop/csvlens/home.nix
    ../../modules/desktop/audio/home.nix
    ../../modules/desktop/fastfetch/home.nix
    ../../modules/desktop/foot/home.nix
    ../../modules/desktop/google-chrome/home.nix
    ../../modules/desktop/hyprland/home.nix
    ../../modules/desktop/i18n/home.nix
    ../../modules/desktop/mazama/home.nix
    ../../modules/desktop/qutebrowser/home.nix
    ../../modules/desktop/stylix/home.nix
    ../../modules/desktop/vicinae/home.nix
    ../../modules/desktop/askpass/home.nix
    ../../modules/desktop/vicinae-bitwarden/home.nix
    ../../modules/leisure/minecraft/home.nix
    ../../modules/leisure/lutris/home.nix
    ../../modules/leisure/obs-studio/home.nix
    ../../modules/leisure/artcraft/home.nix
    ../../modules/leisure/spotify/home.nix
    ../../modules/leisure/twitch/home.nix
    ../../modules/leisure/reaper/home.nix
    ../../modules/os/ipu6/home.nix
    ../../modules/os/network-scripts/home.nix
    ../../modules/os/powersaver/home.nix
    ../../modules/projects/home.nix
  ];
}
