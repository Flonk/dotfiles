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
        prev=$(hyprctl -j activewindow | jq -r '.address // empty')
        dsp() { hyprctl dispatch "$1" >/dev/null; sleep 0.1; }
        dsp "hl.dsp.focus({ window = \"address:$addr\" })"
        dsp 'hl.dsp.send_shortcut({ mods = "CTRL", key = "v" })'
        dsp 'hl.dsp.send_shortcut({ mods = "", key = "Return" })'
        [ -z "$prev" ] || [ "$prev" = "$addr" ] || dsp "hl.dsp.focus({ window = \"address:$prev\" })"
      '';
    })
  ];
}
