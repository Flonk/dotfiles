{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.t3os.module.desktop.qutebrowser;

  # qutebrowser package, shadowed so every launch path (desktop entry,
  # hyprland $browser keybind, terminal, xdg-open link handler) runs inside
  # a memory-capped transient systemd scope. A qutebrowser/QtWebEngine leak
  # then kills qutebrowser via the cgroup OOM-killer instead of freezing the
  # laptop. See obsidian://claude/video-setup.
  basePkg = pkgs.qutebrowser;

  cappedLauncher = pkgs.writeShellScript "qutebrowser-capped" ''
    ${lib.optionalString cfg.softwareVideoDecode ''
      export QTWEBENGINE_CHROMIUM_FLAGS="--disable-accelerated-video-decode ''${QTWEBENGINE_CHROMIUM_FLAGS:-}"
    ''}
    ${lib.optionalString cfg.softwareCompositing ''
      export QTWEBENGINE_CHROMIUM_FLAGS="--disable-gpu-compositing ''${QTWEBENGINE_CHROMIUM_FLAGS:-}"
    ''}
    ${lib.optionalString cfg.disableGpuMemoryBufferVideoFrames ''
      export QTWEBENGINE_CHROMIUM_FLAGS="--disable-gpu-memory-buffer-video-frames ''${QTWEBENGINE_CHROMIUM_FLAGS:-}"
    ''}
    ${lib.optionalString cfg.pinToIgpu ''
      export __EGL_VENDOR_LIBRARY_FILENAMES=/run/opengl-driver/share/glvnd/egl_vendor.d/50_mesa.json
      export __GLX_VENDOR_LIBRARY_NAME=mesa
      export LIBVA_DRIVER_NAME=iHD
    ''}
    rm -f "''${XDG_DATA_HOME:-$HOME/.local/share}/qutebrowser/sessions/_autosave.yml"
    exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet --collect \
      --unit="qutebrowser-$$" \
      --description="qutebrowser" \
      --property=MemoryMax=${cfg.memoryMax} \
      -- ${basePkg}/bin/qutebrowser "$@"
  '';

  cappedQutebrowser = pkgs.runCommand "qutebrowser-${basePkg.version}-capped"
    {
      inherit (basePkg) meta;
      passthru = { inherit (basePkg) version; };
    }
    ''
      mkdir -p $out
      cp -as ${basePkg}/. $out/
      chmod -R +w $out
      rm $out/bin/qutebrowser
      ln -s ${cappedLauncher} $out/bin/qutebrowser
    '';

  mkTabMoveScript = direction:
    let
      isLeft = direction == "left";
      isRight = direction == "right";
      isUp = direction == "up";
      isHorizontal = isLeft || isRight;
      coordIdx = if isHorizontal then "0" else "1";
      filterLess = isLeft || isUp;
      edgeCheck = if isLeft then "_idx <= 0"
                  else if isRight then "_idx >= _cnt - 1"
                  else "True";
      moveCmd = if isLeft then "tab-move -"
                else if isRight then "tab-move +"
                else "noop";
      sortReverse = if filterLess then "True" else "False";
    in
    pkgs.writeText "tab-move-${direction}-or-detach.py" ''
      import json
      import subprocess
      from qutebrowser.utils import objreg
      from qutebrowser.commands import runners

      _wid = None
      for _w in objreg.window_registry:
          if objreg.window_registry[_w].isActiveWindow():
              _wid = _w
              break
      if _wid is None:
          _wid = next(iter(objreg.window_registry))

      _tb = objreg.get('tabbed-browser', scope='window', window=_wid)
      _idx = _tb.widget.currentIndex()
      _cnt = _tb.widget.count()
      _r = runners.CommandRunner(_wid)

      if not (${edgeCheck}):
          _r.run('${moveCmd}')
      else:
          _gave = False
          try:
              _active = json.loads(subprocess.check_output(
                  ['hyprctl', 'activewindow', '-j'],
              ))
              _clients = json.loads(subprocess.check_output(
                  ['hyprctl', 'clients', '-j'],
              ))
              _my_addr = _active['address']
              _my_coord = _active['at'][${coordIdx}]
              _my_ws = _active['workspace']['id']

              _qbs = [
                  c for c in _clients
                  if c['address'] != _my_addr
                  and c['workspace']['id'] == _my_ws
                  and 'qutebrowser' in c.get('class', ''')
              ]

              _candidates = sorted(
                  [c for c in _qbs
                   if c['at'][${coordIdx}] ${if filterLess then "<" else ">"} _my_coord],
                  key=lambda c: c['at'][${coordIdx}],
                  reverse=${sortReverse},
              )
              if not _candidates:
                  _candidates = [
                      c for c in _qbs if c['at'][${coordIdx}] == _my_coord
                  ]

              if _candidates:
                  _best = _candidates[0]
                  _target_title = _best['title']
                  for _qw_id in objreg.window_registry:
                      if _qw_id == _wid:
                          continue
                      _qwin = objreg.window_registry[_qw_id]
                      if _qwin.windowTitle() == _target_title:
                          _r.run('tab-give ' + str(_qw_id))
                          _ttb = objreg.get(
                              'tabbed-browser', scope='window',
                              window=_qw_id,
                          )
                          _ttb.widget.setCurrentIndex(
                              _ttb.widget.count() - 1,
                          )
                          subprocess.check_call(
                              ['hyprctl', 'dispatch', 'focuswindow',
                               'address:' + _best['address']],
                          )
                          _gave = True
                          break
          except Exception:
              pass

          if not _gave:
              _r.run('tab-give')
    '';

  mkMergeScript = workspaceOnly:
    pkgs.writeText "merge-qutebrowsers${if workspaceOnly then "-ws" else ""}.py" ''
      import json
      import subprocess
      from qutebrowser.utils import objreg
      from qutebrowser.commands import runners

      _wid = None
      for _w in objreg.window_registry:
          if objreg.window_registry[_w].isActiveWindow():
              _wid = _w
              break
      if _wid is None:
          _wid = next(iter(objreg.window_registry))

      _r = runners.CommandRunner(_wid)

      try:
          _active = json.loads(subprocess.check_output(
              ['hyprctl', 'activewindow', '-j'],
          ))
          _clients = json.loads(subprocess.check_output(
              ['hyprctl', 'clients', '-j'],
          ))
          _my_addr = _active['address']
          _my_ws = _active['workspace']['id']

          _qbs = [
              c for c in _clients
              if c['address'] != _my_addr
              and 'qutebrowser' in c.get('class', ''')
              ${if workspaceOnly then "and c['workspace']['id'] == _my_ws" else ""}
          ]

          for _c in _qbs:
              _target_title = _c['title']
              for _qw_id in list(objreg.window_registry):
                  if _qw_id == _wid:
                      continue
                  _qwin = objreg.window_registry.get(_qw_id)
                  if _qwin is None:
                      continue
                  if _qwin.windowTitle() == _target_title:
                      _other_r = runners.CommandRunner(_qw_id)
                      _other_tb = objreg.get(
                          'tabbed-browser', scope='window',
                          window=_qw_id,
                      )
                      _cnt = _other_tb.widget.count()
                      for _i in range(_cnt):
                          _other_r.run('tab-give ' + str(_wid))
                      break
      except Exception:
          pass
    '';

  tabMoveLeft  = mkTabMoveScript "left";
  tabMoveRight = mkTabMoveScript "right";
  tabMoveUp    = mkTabMoveScript "up";
  tabMoveDown  = mkTabMoveScript "down";
  mergeWorkspace = mkMergeScript true;
  mergeAll       = mkMergeScript false;
in
{
  config = lib.mkIf config.t3os.module.desktop.qutebrowser.enable {
    xdg.configFile."qutebrowser/greasemonkey/youtube-ads.js".source = ./youtube-ads.js;

    systemd.user.services.qutebrowser-adblock-update = {
      Unit.Description = "Update qutebrowser adblock lists";
      Service = {
        Type = "oneshot";
        ExecStart = toString (pkgs.writeShellScript "qutebrowser-adblock-update" ''
          ls "''${XDG_RUNTIME_DIR}"/qutebrowser/ipc-* >/dev/null 2>&1 || exit 0
          exec ${basePkg}/bin/qutebrowser ":adblock-update"
        '');
      };
    };

    systemd.user.timers.qutebrowser-adblock-update = {
      Unit.Description = "Update qutebrowser adblock lists";
      Timer = {
        OnStartupSec = "10min";
        OnUnitActiveSec = "1d";
      };
      Install.WantedBy = [ "timers.target" ];
    };

    xdg.desktopEntries.qutebrowser = {
      name = "qutebrowser";
      exec = "env LIBVA_DRIVER_NAME=iHD qutebrowser %u";
      mimeType = [ "text/html" "x-scheme-handler/http" "x-scheme-handler/https" ];
    };

    xdg.mimeApps.defaultApplications = {
      "x-scheme-handler/http" = "qutebrowser.desktop";
      "x-scheme-handler/https" = "qutebrowser.desktop";
      "text/html" = "qutebrowser.desktop";
    };

    programs.qutebrowser = {
      enable = true;
      package = cappedQutebrowser;

      loadAutoconfig = true;

      searchEngines = {
        DEFAULT = "https://www.google.com/search?q={}";
      };

      settings = {
        url.start_pages = [ "https://news.ycombinator.com" ];
        url.default_page = "https://news.ycombinator.com";
        tabs.last_close = "close";
        auto_save.session = false;

        content = {
          notifications.enabled = false;
          geolocation = false;
          register_protocol_handler = false;
          persistent_storage = true;
          mouse_lock = true;
          javascript.clipboard = "access-paste";
          tls.certificate_errors = "block";
        };
        downloads.location.prompt = false;

        content.blocking = {
          enabled = true;
          method = "both";
          adblock.lists = [
            "https://easylist.to/easylist/easylist.txt"
            "https://easylist.to/easylist/easyprivacy.txt"
            "https://secure.fanboy.co.nz/fanboy-annoyance.txt"
            "https://secure.fanboy.co.nz/fanboy-cookiemonster.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/filters.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/badware.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/privacy.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/quick-fixes.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/unbreak.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/resource-abuse.txt"
            "https://raw.githubusercontent.com/uBlockOrigin/uAssets/master/filters/annoyances-others.txt"
            "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=adblockplus&showintro=0&mimetype=plaintext"
            "https://malware-filter.gitlab.io/malware-filter/urlhaus-filter-online.txt"
          ];
          hosts.lists = [
            "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts"
          ];
        };
      };

      extraConfig = ''
        c.bindings.default['normal'] = {}
      '';

      keyBindings = {
        normal = {
          "<Escape>" = "clear-keychain ;; search ;; fullscreen --leave";
          ":" = "cmd-set-text :";
          "i" = "mode-enter passthrough";
          "o" = "cmd-set-text -s :open";
          "<F6>" = "cmd-set-text -s :open";
          "<Ctrl+Shift+t>" = "undo";
          "<Ctrl+t>" = "cmd-set-text -s :open -t";
          "O" = "cmd-set-text -s :open -t";
          "<Ctrl+w>" = "tab-close";
          "<Ctrl+Shift+n>" = "open -p";
          "<Ctrl+Tab>" = "tab-next";
          "<Ctrl+Shift+Tab>" = "tab-prev";
          "<Ctrl+Left>" = "back";
          "<Ctrl+Right>" = "forward";
          "<Ctrl+f>" = "cmd-set-text /";
          "n" = "search-next";
          "N" = "search-prev";
          "<F12>" = "devtools";
          "<Alt+Up>"    = "scroll-px 0 -300";
          "<Alt+Down>"  = "scroll-px 0 300";
          "<Alt+Left>"  = "tab-prev";
          "<Alt+Right>" = "tab-next";
          "<Alt+Shift+Left>"  = "debug-pyeval -q exec(open('${tabMoveLeft}').read())";
          "<Alt+Shift+Right>" = "debug-pyeval -q exec(open('${tabMoveRight}').read())";
          "<Alt+Shift+Up>"    = "debug-pyeval -q exec(open('${tabMoveUp}').read())";
          "<Alt+Shift+Down>"  = "debug-pyeval -q exec(open('${tabMoveDown}').read())";
          "<Alt+1>" = "tab-focus 1";
          "<Alt+2>" = "tab-focus 2";
          "<Alt+3>" = "tab-focus 3";
          "<Alt+4>" = "tab-focus 4";
          "<Alt+5>" = "tab-focus 5";
          "<Alt+6>" = "tab-focus 6";
          "<Alt+7>" = "tab-focus 7";
          "<Alt+8>" = "tab-focus 8";
          "<Alt+9>" = "tab-focus 9";
          "<Alt+0>" = "tab-focus 10";
          "yy" = "yank";
          "<Ctrl+0>" = "zoom";
          "<Ctrl++>" = "zoom-in";
          "<Ctrl+->" = "zoom-out";
          "<Ctrl+r>" = "reload";
          "<Alt+m>"         = "debug-pyeval -q exec(open('${mergeWorkspace}').read())";
          "<Alt+Shift+m>"   = "debug-pyeval -q exec(open('${mergeAll}').read())";
        };
        passthrough = {
          "<Escape>" = "mode-leave";
          "<Shift+Escape>" = "fake-key <Escape>";
          "<Ctrl+t>" = "cmd-set-text -s :open -t";
          "<Ctrl+f>" = "cmd-set-text /";
          "<Ctrl+Tab>" = "tab-next";
          "<Ctrl+Shift+Tab>" = "tab-prev";
        };
      };
    };
  };
}
