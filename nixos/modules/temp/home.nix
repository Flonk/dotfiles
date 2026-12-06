{
  pkgs,
  lib,
  config,
  ...
}:
lib.mkIf config.t3os.module.temp.enable {
  home.packages = [
    (pkgs.writeShellApplication {
      name = "bwnotify";
      runtimeInputs = [ pkgs.jq ];
      text = ''
        addr=$(hyprctl -j clients | jq -r '[.[] | select(.workspace.id == 1 and (.class | test("chrome"; "i")))] | sort_by(.focusHistoryID) | first | .address // empty')
        [ -n "$addr" ] || { echo "no chrome on workspace 1" >&2; exit 1; }
        hyprctl dispatch "hl.dsp.send_shortcut({ mods = \"CTRL\", key = \"v\", window = \"address:$addr\" })" >/dev/null
        sleep 0.1
        hyprctl dispatch "hl.dsp.send_shortcut({ mods = \"\", key = \"Return\", window = \"address:$addr\" })" >/dev/null
      '';
    })
  ];
}
