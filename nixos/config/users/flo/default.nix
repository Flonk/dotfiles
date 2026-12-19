{
  pkgs,
  lib,
  ...
}:
{
  imports = [
    ./flo-userconfig.nix
    ../common.nix
  ];

  home = {
    packages = with pkgs; [
      nautilus
      hyprpaper
      hyprshot
      tesseract

      brightnessctl
      playerctl
      networkmanagerapplet
      pavucontrol
      libnotify
      blueman
      nwg-look
      wl-clipboard
      bluetui

      cool-retro-term

      postman

      musescore
      (discord.override {
        unwrappedDiscord = discord.unwrappedDiscord.overrideAttrs (old: {
          postInstall = (old.postInstall or "") + ''
            bi=$out/opt/Discord/resources/build_info.json
            ${lib.getExe jq} --arg m $out/opt/Discord/modules '. + {localModulesRoot: $m}' $bi > bi.tmp
            mv bi.tmp $bi
          '';
        });
      })
      vlc
      networkmanager

      jetbrains.idea
      unityhub

      pkgs.nerd-fonts.dejavu-sans-mono
      (pkgs.stdenvNoCC.mkDerivation {
        pname = "teko";
        version = "1.0";
        src = ../../../assets/fonts/teko;
        installPhase = ''
          mkdir -p $out/share/fonts/truetype
          cp *.ttf $out/share/fonts/truetype/
        '';
      })
      (pkgs.stdenvNoCC.mkDerivation {
        pname = "hypik";
        version = "1.0";
        src = ../../../assets/fonts/hypik;
        installPhase = ''
          mkdir -p $out/share/fonts/opentype
          cp *.otf $out/share/fonts/opentype/
        '';
      })
    ];

    username = "flo";
    homeDirectory = "/home/flo";

    stateVersion = "25.05";
  };

  nixpkgs.config.allowUnfree = true;
  nixpkgs.config.permittedInsecurePackages = [ "electron-39.8.10" ];

  systemd.user.startServices = "sd-switch";

  fonts.fontconfig.enable = true;

  programs.bash.bashrcExtra = ''
    [[ $- == *i* ]] && shopt -s xpg_echo
  '';

  programs.distrobox.enable = true;

  gtk = {
    enable = true;
  };

}
