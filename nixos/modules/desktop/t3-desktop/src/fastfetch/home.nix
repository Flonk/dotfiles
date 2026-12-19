{
  config,
  lib,
  pkgs,
  ...
}:
let
  g = config.programs.t3-desktop;
  hex = lib.removePrefix "#" g.stylix.accent;
  channel = i: toString (lib.fromHexString (builtins.substring i 2 hex));
  accent = "38;2;${channel 0};${channel 2};${channel 4}";
  accentAnsi = pkgs.writeShellApplication {
    name = "t3os-accent-ansi";
    runtimeInputs = [ pkgs.coreutils ];
    runtimeEnv.T3OS_NIX_ACCENT = g.stylix.accent;
    text = ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/t3os/accent"
      value="$T3OS_NIX_ACCENT"
      if [ -r "$state" ]; then
        live=$(tr -d '[:space:]' < "$state")
        [[ "$live" =~ ^#[0-9a-fA-F]{6}$ ]] && value="$live"
      fi
      h=''${value#\#}
      printf '38;2;%d;%d;%d\n' "$((16#''${h:0:2}))" "$((16#''${h:2:2}))" "$((16#''${h:4:2}))"
    '';
  };
in
{
  config = lib.mkIf (g.fastfetch.enable && config.programs.fastfetch.enable) {
    home.packages = [ accentAnsi ];
    programs.zsh.initContent = lib.mkAfter ''
      fastfetch() {
        local c
        c=$(t3os-accent-ansi)
        command fastfetch --logo-color-1 "$c" --color-keys "$c" --color-title "$c" "$@"
      }
    '';
    programs.fastfetch.settings = {
      logo = lib.mkForce {
        type = "file";
        source = "${../../ascii.txt}";
        color."1" = accent;
        padding = {
          top = 1;
          left = 2;
          right = 3;
        };
      };
      display.color = {
        keys = accent;
        title = accent;
      };
    };
  };
}
