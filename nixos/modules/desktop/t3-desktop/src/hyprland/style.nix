{
  config,
  lib,
  ...
}:
let
  accent = config.programs.t3-desktop.stylix.accent;
  rgba = hex: "rgba(${builtins.substring 1 6 hex}ff)";
  borderColor = rgba accent;
  black = "rgba(000000ff)";
  inactiveBorderColor = black;
  tabBg = black;
  error = "rgba(f07178ff)";
in
{
  config = lib.mkIf config.programs.t3-desktop.hyprland.enable {
    wayland.windowManager.hyprland.settings.config = {
      general = {
        "col.active_border" = lib.mkForce borderColor;
        "col.inactive_border" = lib.mkForce inactiveBorderColor;
      };

      group = {
        "col.border_active" = lib.mkForce borderColor;
        "col.border_inactive" = lib.mkForce inactiveBorderColor;
        "col.border_locked_active" = lib.mkForce borderColor;
        "col.border_locked_inactive" = lib.mkForce inactiveBorderColor;

        groupbar = {
          "col.active" = lib.mkForce borderColor;
          "col.locked_active" = lib.mkForce borderColor;
          "col.inactive" = lib.mkForce tabBg;
          "col.locked_inactive" = lib.mkForce tabBg;
          text_color = lib.mkForce borderColor;
        };
      };

      decoration.shadow.color = lib.mkForce "rgba(00000022)";

      plugin.hy3.tabs.colors = {
        active = borderColor;
        active_border = borderColor;
        active_text = black;

        active_alt_monitor = tabBg;
        active_alt_monitor_border = tabBg;
        active_alt_monitor_text = borderColor;

        focused = tabBg;
        focused_border = tabBg;
        focused_text = borderColor;

        locked = tabBg;
        locked_border = tabBg;
        locked_text = borderColor;

        inactive = tabBg;
        inactive_border = tabBg;
        inactive_text = borderColor;

        urgent = tabBg;
        urgent_border = tabBg;
        urgent_text = error;
      };
    };
  };
}
