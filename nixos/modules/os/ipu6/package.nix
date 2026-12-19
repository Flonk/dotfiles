{
  pkgs,
  platform,
  accent,
}:
let
  gst = pkgs.gst_all_1;
  icamerasrc = {
    ipu6 = gst.icamerasrc-ipu6;
    ipu6ep = gst.icamerasrc-ipu6ep;
    ipu6epmtl = gst.icamerasrc-ipu6epmtl;
  }.${platform};
  python = pkgs.python3.withPackages (p: [ p.pygobject3 ]);
  splash = pkgs.runCommand "t3cam-splash" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.pillow ])) ];
  } ''
    mkdir -p $out
    python3 -I ${./splash.py} ${../../desktop/t3-desktop/ascii.txt} \
      ${pkgs.nerd-fonts.dejavu-sans-mono}/share/fonts/truetype/NerdFonts/DejaVuSansM/DejaVuSansMNerdFont-Bold.ttf \
      '${accent}' $out
  '';
in
{
  inherit splash;
  cli = pkgs.writeShellScriptBin "t3cam" ''
    exec ${python}/bin/python3 -I ${./t3cam.py} "$@"
  '';
  daemon = "${python}/bin/python3 -I ${./t3cam.py} daemon";
  environment = {
    T3CAM_SPLASH = "${splash}";
    T3CAM_MOSQUITTO_PUB = "${pkgs.mosquitto}/bin/mosquitto_pub";
    T3CAM_T3CRON = "${import ../../core/eventbus/t3cron/package.nix { inherit pkgs; }}/bin/t3cron";
    GST_REGISTRY = "/run/t3cam/gst-registry.bin";
    GST_DEBUG = "2";
    GST_DEBUG_NO_COLOR = "1";
    GST_PLUGIN_PATH = pkgs.lib.makeSearchPath "lib/gstreamer-1.0" [
      gst.gstreamer
      gst.gst-plugins-base
      gst.gst-plugins-good
      icamerasrc
    ];
    GI_TYPELIB_PATH = pkgs.lib.makeSearchPath "lib/girepository-1.0" [
      pkgs.glib.out
      pkgs.gobject-introspection
      gst.gstreamer.out
      gst.gst-plugins-base
    ];
  };
}
