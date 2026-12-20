{ lib, ... }:
{
  options.t3os.module.desktop.hyprland.enable = lib.mkOption {
    type = lib.types.bool;
    default = false;
  };

  config.t3os.bus.messages."t3os/display/changed" = {
    examples = [
      {
        data = {
          action = "extend";
          target = "left";
          on = "eDP-1, DELL U2720Q";
          layout = [ ];
        };
      }
      {
        data = {
          action = "mirror";
          target = "eDP-1";
          on = "eDP-1, DELL U2720Q";
          layout = [ ];
        };
      }
      {
        data = {
          action = "connected";
          target = "DP-2";
          on = "eDP-1, DELL U2720Q";
          layout = [ ];
        };
      }
    ];
    summary = "The display arrangement changed.";
    data = {
      action = "extend|mirror|only|only-internal|only-external|single|saved|restored|reverted|connected|disconnected";
      target = "string";
      on = "string";
      layout = "array";
    };
    text = {
      by = "action";
      cases = {
        extend = "External displays placed {target|pick:left=left of,right=right of} built-in display.";
        mirror = "All displays now mirror {target}.";
        only-internal = "Switched to built-in display only.";
        only-external = "Switched to external displays only.";
        only = "Only display {target} is on.";
        single = "Only one display is connected, so there is nothing to cycle.";
        saved = "Saved current display layout.";
        restored = "Restored saved display layout.";
        reverted = "Reverted to the previous display layout.";
        connected = "Display {target} was connected.";
        disconnected = "Display {target} was disconnected.";
      };
    };
    detail = "{on}";
    icon = "󰍹";
  };
}
