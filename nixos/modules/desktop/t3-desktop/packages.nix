{
  pkgs,
  rev ? "dev",
  accent ? "#1d9eb6",
  ground ? null,
  scheme ? "ayu-dark",
  frameWidth ? 1920,
  frameHeight ? 1200,
}:
let
  quickshellSrc = builtins.path {
    path = ./src/quickshell;
    name = "t3-desktop-quickshell";
  };
  chromeStatic = builtins.path {
    path = ./src/quickshell/shell/chrome;
    name = "t3-desktop-chrome-static";
    filter = path: type: builtins.elem (baseNameOf path) [ "dots.png" "noise.png" "grain.png" ];
  };
  chrome = pkgs.runCommand "t3-desktop-chrome" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.numpy p.pillow ])) ];
  } ''
    mkdir -p $out
    cp ${chromeStatic}/*.png $out/
    python3 -I ${./dev/bake-chrome.py} '${accent}' $out/gradient.png $out/palette.json '${if ground == null then "" else ground}'
  '';
  neutral = "#cccccc";
  frame = pkgs.runCommand "t3-desktop-frame.png" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.numpy p.pillow ])) ];
  } ''
    python3 -I ${./dev/render-frame.py} "${neutral}" ${toString frameWidth} ${toString frameHeight} ${pkgs.departure-mono}/share/fonts/otf/DepartureMono-Regular.otf $out
  '';
  plymouthTheme = pkgs.runCommand "t3-desktop-plymouth" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.pillow ])) ];
  } ''
    dir=$out/share/plymouth/themes/t3-desktop
    mkdir -p $dir
    cp ${frame} $dir/frame.png
    cp ${./src/plymouth/t3-desktop.script} $dir/t3-desktop.script
    python3 -I -c "from PIL import Image, ImageDraw; s=8; n=10; im=Image.new('RGBA',(n*s,n*s)); ImageDraw.Draw(im).ellipse((0,0,n*s-1,n*s-1), fill='${neutral}'); im.resize((n,n), Image.LANCZOS).save('$dir/dot.png')"
    cat > $dir/t3-desktop.plymouth <<EOF
    [Plymouth Theme]
    Name=t3-desktop
    Description=T3 desktop loading screen
    ModuleName=script

    [script]
    ImageDir=$dir
    ScriptFile=$dir/t3-desktop.script
    EOF
  '';
  accentScheme = pkgs.runCommand "t3-desktop-scheme.yaml" {
    nativeBuildInputs = [ (pkgs.python3.withPackages (p: [ p.numpy p.pillow ])) ];
  } ''
    python3 -I ${./dev/bake-chrome.py} scheme ${pkgs.base16-schemes}/share/themes/${scheme}.yaml '${accent}' $out
  '';
in
{
  inherit chrome;
  inherit accentScheme;
  inherit frame neutral;
  inherit plymouthTheme;

  default = pkgs.writeShellApplication {
    name = "t3-desktop";
    runtimeInputs = with pkgs; [
      bluez
      brightnessctl
      coreutils
      curl
      findutils
      gawk
      gnugrep
      iproute2
      libnotify
      networkmanager
      pipewire
      quickshell
      wl-clipboard
      wireplumber
    ];
    text = ''
      exec quickshell --path ${quickshellSrc}/shell "$@"
    '';
  };

  hy3 = pkgs.hyprlandPlugins.hy3.overrideAttrs {
    src = builtins.path {
      path = ./src/hy3;
      name = "source";
    };
    NIX_CFLAGS_COMPILE = "-DHY3_CHROME_DIR=\"${chrome}\"";
  };
}
