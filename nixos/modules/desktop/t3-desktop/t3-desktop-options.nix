{ pkgs, lib, ... }:
with lib;
let
  asciiDefault = builtins.readFile ./ascii.txt;

  lockScript = pkgs.writeShellScript "t3-desktop-lock" ''
    for i in $(seq 20); do
      ${pkgs.quickshell}/bin/quickshell ipc call lock lock && exit 0
      sleep 0.5
    done
    exit 1
  '';
in
{
  options.programs.t3-desktop = {

    hyprland.enable = mkEnableOption "t3-desktop hyprland session";

    retheme = mkOption {
      type = types.nullOr types.path;
      default = null;
      internal = true;
      description = "Recolours an app's stylix theme to the live accent: `retheme zed|vscode` with the t3os/theme/changed data on stdin.";
    };

    palette = mkOption {
      type = types.nullOr types.path;
      default = null;
      internal = true;
      description = "Prints the live palette as JSON: base00-base0F of the accent-tinted scheme, accent and ground.";
    };

    quickshell = {
      enable = mkEnableOption "t3-desktop quickshell bar and lockscreen";

      lockCommand = mkOption {
        type = types.str;
        readOnly = true;
        default = "${lockScript}";
        description = "Command to lock the screen via quickshell IPC. Use this in hyprland binds etc.";
      };
    };

    spectrum.target = mkOption {
      type = types.str;
      default = "easyeffects_sink";
      description = "PipeWire node the media widget's spectrum listens to; a sink is captured from its monitor. Use @DEFAULT_SINK@ to follow the default output";
    };

    twitch.enable = lib.mkEnableOption "the go-live toggle in the recorder and the twitch mode of the bar";

    label = {
      size = mkOption {
        type = types.int;
        default = 10;
        description = "Pixel size of the T3 label text used by the chrome header, hy3 tabs and qutebrowser tabs";
      };
      tracking = mkOption {
        type = types.float;
        default = 1.2;
        description = "Letter spacing in pixels of the T3 label text";
      };
    };

    fastfetch.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Use the T3 block logo and accent-coloured keys in fastfetch (only applies when fastfetch is enabled)";
    };

    starship.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Add the accent to the starship palette as `accent` (only applies when starship is enabled)";
    };

    foot = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Give foot the ground colour with transparency so the desktop ground and grain show through (only applies when foot is enabled)";
      };
      alpha = mkOption {
        type = types.float;
        default = 1.0;
        description = "Foot background opacity";
      };
    };

    qutebrowser.enable = mkOption {
      type = types.bool;
      default = true;
      description = "T3 chrome styling for qutebrowser (only applies when qutebrowser is enabled)";
    };

    stylix = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Stylix theming for the t3-desktop desktop (requires the stylix home-manager module to be imported)";
      };
      scheme = mkOption {
        type = types.str;
        default = "ayu-dark";
        description = "Base16 scheme name (filename without .yaml) from base16-schemes";
      };
      accentScheme = mkOption {
        type = types.bool;
        default = true;
        description = "Tint the base16 scheme towards the accent: backgrounds take the accent hue, the colour slot (base08-base0E) nearest the accent's hue becomes the accent at that slot's lightness";
      };
      accent = mkOption {
        type = types.str;
        default = "#ff9624";
        description = "Accent color (borders, active tabs, bar highlights)";
      };
      ground = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Desktop ground colour behind the windows, inside the chrome frame; derived from the accent when null";
      };
    };

    wallpaper = mkOption {
      type = types.nullOr (types.either types.path types.package);
      default = null;
      description = "Wallpaper image; served by stylix when enabled, otherwise via hyprpaper";
    };

    vicinae.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Ship the vicinae launcher (requires the vicinae home-manager module to be imported)";
    };

    sound = {
      enable = mkOption {
        type = types.bool;
        default = true;
        description = "Play the t3 desktop sounds for login, notifications, agents waiting for input and errors, screenshots, volume and USB devices";
      };
      volume = mkOption {
        type = types.float;
        default = 0.8;
        description = "Playback volume of the t3 desktop sounds, 0 to 1, on top of the system volume";
      };
    };

    i18n = {
      enable = mkEnableOption "fcitx5 input-method switching (t3-desktop-i18n CLI, bar widget)";

      defaultLayout = mkOption {
        type = types.str;
        default = "us";
      };

      inputMethods = mkOption {
        type = types.listOf (
          types.submodule {
            options = {
              im = mkOption { type = types.str; };
              label = mkOption { type = types.str; };
              layout = mkOption {
                type = types.str;
                default = "";
              };
            };
          }
        );
        default = [
          {
            im = "keyboard-us";
            label = "ENGLISH";
          }
        ];
      };
    };

    theme = mkOption {
      type = types.nullOr (
        types.submodule {
          options = {
            asciiArt = mkOption {
              type = types.lines;
              default = asciiDefault;
              description = "ASCII art rendered into the GRUB theme";
            };
            bg_base = mkOption { type = types.str; };
            bg_active = mkOption { type = types.str; };
            accent = mkOption { type = types.str; };
            fg_primary = mkOption { type = types.str; };
          };
        }
      );
      default = null;
      description = "Shared theme for GRUB. If null, hardcoded defaults are used.";
    };

    login = {
      enable = mkEnableOption "greetd with a plain tty login (agreety)";

      exec = mkOption {
        type = types.str;
        description = "Session command started after login (e.g. "start-hyprland")";
      };

      autologinUser = mkOption {
        type = types.nullOr types.str;
        default = null;
        description = "Log this user straight into the session on boot, behind the quickshell login lock; the tty login stays for after a logout";
      };
    };

    plymouth.enable = mkEnableOption "t3-desktop Plymouth loading screen (quiet boot)";

    grub = {
      enable = mkEnableOption "t3-desktop GRUB theme";

      resolution = {
        width = mkOption {
          type = types.int;
          default = 1920;
        };
        height = mkOption {
          type = types.int;
          default = 1080;
        };
      };

      font = {
        family = mkOption {
          type = types.str;
          default = "DejaVu Sans Mono";
          description = "Font family name used in theme.txt";
        };
        regular = mkOption {
          type = types.path;
          default = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono.ttf";
          description = "Path to regular weight TTF";
        };
        bold = mkOption {
          type = types.path;
          default = "${pkgs.dejavu_fonts}/share/fonts/truetype/DejaVuSansMono-Bold.ttf";
          description = "Path to bold weight TTF";
        };
      };

      useOSProber = mkOption {
        type = types.bool;
        default = true;
        description = "Whether to enable os-prober for detecting other OSes";
      };
    };
  };
}
