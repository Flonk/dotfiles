{
  pkgs ? import <nixpkgs> { },
}:

pkgs.mkShell {
  packages = with pkgs; [
    go
    grub2
    imagemagick
    jq
    just
    mtools
    OVMF.fd
    (python3.withPackages (p: [ p.numpy p.pillow ]))
    qemu
    qt6.qtshadertools
    quickshell
    tmux
    watchexec
    xorriso
  ];

  T3_DESKTOP_DEJAVU = "${pkgs.dejavu_fonts}/share/fonts/truetype";
  T3_DESKTOP_DEPARTURE = "${pkgs.departure-mono}/share/fonts/otf/DepartureMono-Regular.otf";
  QML_IMPORT_PATH = "${pkgs.qt6.qtmultimedia}/lib/qt-6/qml";
  QT_PLUGIN_PATH = "${pkgs.qt6.qtmultimedia}/lib/qt-6/plugins";
}
