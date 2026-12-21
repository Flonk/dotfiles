{
  config,
  lib,
  pkgs,
  ...
}:
let
  g = config.programs.t3-desktop;
  s = config.lib.stylix.colors.withHashtag;
  t3Pkgs = import ../../packages.nix {
    inherit pkgs;
    accent = g.stylix.accent;
    ground = g.stylix.ground;
  };
  palette = builtins.fromJSON (builtins.readFile "${t3Pkgs.chrome}/palette.json");

  channels = hex: map (i: lib.fromHexString (builtins.substring i 2 (lib.removePrefix "#" hex))) [ 0 2 4 ];
  toHex = cs: "#" + lib.concatMapStrings (c: lib.fixedWidthString 2 "0" (lib.toLower (lib.toHexString c))) cs;
  mix = a: b: t: toHex (lib.zipListsWith (x: y: builtins.floor (x + (y - x) * t + 0.5)) (channels a) (channels b));

  ink = "#000000";
  cream = "#ddd6c4";
  ground = palette.ground;
  accent = g.stylix.accent;
  dimCream = mix ground cream 0.5;
  danger = s.base08;
  warn = s.base0A;

in
{
  config = lib.mkIf (g.qutebrowser.enable && config.programs.qutebrowser.enable) {
    stylix.targets.qutebrowser.colors.enable = false;

    home.file."${config.xdg.configHome}/qutebrowser/config.py".onChange = lib.mkForce ''
      state="''${XDG_STATE_HOME:-$HOME/.local/state}/t3os"
      mkdir -p "$state" && touch "$state/qute-reload"
    '';

    programs.qutebrowser.extraConfig = lib.mkAfter ''
      c.tabs.padding = {"top": 5, "bottom": 6, "left": 10, "right": 10}
      c.tabs.indicator.padding = {"top": 0, "bottom": 0, "left": 0, "right": 6}
      c.statusbar.padding = {"top": 4, "bottom": 4, "left": 8, "right": 8}
      c.hints.padding = {"top": 1, "bottom": 1, "left": 4, "right": 4}

      from qutebrowser.mainwindow import tabwidget as _gx_tw
      from qutebrowser.qt.gui import QFont, QFontMetrics, QPalette, QColor
      from qutebrowser.qt.widgets import QStyle
      from qutebrowser.qt.core import Qt

      def _gx_label(font):
          font = QFont(font)
          font.setCapitalization(QFont.Capitalization.AllUppercase)
          font.setLetterSpacing(QFont.SpacingType.AbsoluteSpacing, 1.0)
          font.setHintingPreference(QFont.HintingPreference.PreferFullHinting)
          font.setStyleStrategy(QFont.StyleStrategy.NoAntialias)
          return font

      if not hasattr(_gx_tw.TabBarStyle, "_gx_base_draw"):
          _gx_tw.TabBarStyle._gx_base_draw = _gx_tw.TabBarStyle.drawControl
          _gx_tw.TabBar._gx_base_init_option = _gx_tw.TabBar.initStyleOption

      def _gx_draw_control(self, element, opt, p, widget=None):
          base = _gx_tw.TabBarStyle._gx_base_draw
          if (element == QStyle.ControlElement.CE_TabBarTab and widget is not None
                  and opt.state & QStyle.StateFlag.State_Selected and not widget.window().isActiveWindow()):
              opt.state &= ~QStyle.StateFlag.State_Selected
              opt.palette.setColor(QPalette.ColorRole.Window, QColor("${ink}"))
              opt.palette.setColor(QPalette.ColorRole.WindowText, QColor(_gx_tw.TabBarStyle._gx_accent))
          if element != QStyle.ControlElement.CE_TabBarTabLabel:
              return base(self, element, opt, p, widget)
          p.save()
          p.setFont(_gx_label(p.font()))
          try:
              base(self, element, opt, p, widget)
          finally:
              p.restore()

      def _gx_init_style_option(self, opt, idx):
          _gx_tw.TabBar._gx_base_init_option(self, opt, idx)
          rect = self._our_style.subElementRect(QStyle.SubElement.SE_TabBarTabText, opt, self)
          opt.text = QFontMetrics(_gx_label(self.font())).elidedText(
              self.tabText(idx), self.elideMode(), rect.width(), Qt.TextFlag.TextShowMnemonic)

      _gx_tw.TabBarStyle.drawControl = _gx_draw_control
      _gx_tw.TabBar.initStyleOption = _gx_init_style_option

      from qutebrowser.qt.core import QRect, QPoint, QSize
      from qutebrowser.qt.gui import QImage, QColor, QPixmap

      if not hasattr(_gx_tw.TabBarStyle, "_gx_base_icon_rect"):
          _gx_tw.TabBarStyle._gx_base_icon_rect = _gx_tw.TabBarStyle._get_icon_rect
      if not hasattr(_gx_tw.TabBarStyle, "_gx_base_layout"):
          _gx_tw.TabBarStyle._gx_base_layout = _gx_tw.TabBarStyle._tab_layout
      _gx_tw.TabBarStyle._gx_dithered = {}
      _GX_TUCK = 0.22

      def _gx_get_icon_rect(self, opt, text_rect):
          r = _gx_tw.TabBarStyle._gx_base_icon_rect(self, opt, text_rect)
          if not r.isValid() or not opt.iconSize.isValid():
              return r
          s = opt.iconSize
          return QRect(QPoint(opt.rect.left() - int(s.width() * _GX_TUCK), text_rect.center().y() + 1 - s.height() // 2), s)

      def _gx_tab_layout(self, opt):
          _gx_hook_focus()
          lay = _gx_tw.TabBarStyle._gx_base_layout(self, opt)
          if lay.icon.isValid():
              lay.text.setLeft(lay.icon.right() + 1 + _gx_tw.TabBarStyle.ICON_PADDING)
          lay.text.translate(0, -1)
          return lay

      def _gx_dither(icon, grid, inks):
          src = icon.pixmap(QSize(grid, grid)).toImage().convertToFormat(QImage.Format.Format_ARGB32)
          src = src.scaled(grid, grid, Qt.AspectRatioMode.IgnoreAspectRatio, Qt.TransformationMode.SmoothTransformation)
          w, h = src.width(), src.height()
          px = [[QColor.fromRgba(src.pixel(x, y)) for x in range(w)] for y in range(h)]
          lum = lambda c: 0.2126 * c.redF() + 0.7152 * c.greenF() + 0.0722 * c.blueF()
          edge = [px[y][x] for y in range(h) for x in range(w) if x in (0, w - 1) or y in (0, h - 1)]
          clear = sum(1 for c in edge if c.alphaF() < 0.5) > len(edge) / 2
          solid = [c for c in edge if c.alphaF() >= 0.5]
          back = sum(lum(c) for c in solid) / len(solid) if solid else 0.0
          shown = [c for row in px for c in row if c.alphaF() >= 0.5]
          if clear:
              ls = [lum(c) for c in shown] or [0.0]
              lo, hi = min(ls), max(ls)
              tone = lambda c: 0.5 + 0.5 * ((lum(c) - lo) / (hi - lo) if hi - lo > 0.08 else 1.0)
          else:
              far = max([abs(lum(c) - back) for c in shown] or [0.0])
              tone = lambda c: min(1.0, abs(lum(c) - back) / far) if far > 0.04 else 0.0
          bucket = lambda c: None if c.alphaF() < 0.5 else (c.red() >> 5, c.green() >> 5, c.blue() >> 5)
          raw = icon.pixmap(QSize(32, 32)).toImage().convertToFormat(QImage.Format.Format_ARGB32)
          rw, rh = raw.width(), raw.height()
          rpx = [QColor.fromRgba(raw.pixel(x, y)) for y in range(rh) for x in range(rw)]
          redge = [QColor.fromRgba(raw.pixel(x, y)) for y in range(rh) for x in range(rw) if x in (0, rw - 1) or y in (0, rh - 1)]
          counts = {}
          for c in rpx:
              k = bucket(c)
              counts[k] = counts.get(k, 0) + 1
          top = sorted(counts, key=counts.get, reverse=True)[:2]
          if len(top) == 2 and counts[top[0]] + counts[top[1]] >= 0.9 * max(1, len(rpx)):
              edges = {}
              for c in redge:
                  k = bucket(c)
                  edges[k] = edges.get(k, 0) + 1
              off = max(top, key=lambda k: edges.get(k, 0))
              on = top[1] if off == top[0] else top[0]
              centre = lambda k: (None if k is None else tuple(v * 32 + 16 for v in k))
              def near(c, k):
                  if k is None:
                      return 0 if c.alphaF() < 0.5 else 999
                  if c.alphaF() < 0.5:
                      return 999
                  m = centre(k)
                  return abs(c.red() - m[0]) + abs(c.green() - m[1]) + abs(c.blue() - m[2])
              tone = lambda c: 1.0 if near(c, on) < near(c, off) else 0.0
          levels = len(inks)
          out = QImage(w, h, QImage.Format.Format_ARGB32)
          out.fill(0)
          rgba = [i.rgba() for i in inks]
          for y in range(h):
              for x in range(w):
                  c = px[y][x]
                  v = c.alphaF() * tone(c)
                  q = min(levels, int(v * levels + 0.5))
                  if q > 0:
                      out.setPixel(x, y, rgba[q - 1])
          return QPixmap.fromImage(out)

      def _gx_draw_icon(self, layouts, opt, p):
          size = layouts.icon.size()
          grid = max(4, size.width())
          selected = bool(opt.state & QStyle.StateFlag.State_Selected)
          a = QColor(_gx_tw.TabBarStyle._gx_accent)
          k = QColor("${ink}")
          mixed = lambda t, base, top: QColor(int(base.red() + (top.red() - base.red()) * t), int(base.green() + (top.green() - base.green()) * t), int(base.blue() + (top.blue() - base.blue()) * t))
          steps = (0.6, 1.0)
          inks = [mixed(t, a, k) for t in steps] if selected else [mixed(t, k, a) for t in steps]
          key = (opt.icon.cacheKey(), grid, selected, a.name(), len(steps))
          cache = _gx_tw.TabBarStyle._gx_dithered
          pm = cache.get(key)
          if pm is None:
              pm = _gx_dither(opt.icon, grid * 3, inks).scaled(grid, grid, Qt.AspectRatioMode.KeepAspectRatio, Qt.TransformationMode.SmoothTransformation)
              if len(cache) > 512:
                  cache.clear()
              cache[key] = pm
          p.save()
          p.setClipRect(opt.rect)
          self._base_style().drawItemPixmap(p, layouts.icon, Qt.AlignmentFlag.AlignCenter, pm)
          p.restore()

      _gx_tw.TabBarStyle._get_icon_rect = _gx_get_icon_rect
      _gx_tw.TabBarStyle._tab_layout = _gx_tab_layout
      _gx_tw.TabBarStyle._draw_icon = _gx_draw_icon

      import os as _gx_os, re as _gx_re

      def _gx_accent():
          state = _gx_os.environ.get("XDG_STATE_HOME") or _gx_os.path.expanduser("~/.local/state")
          try:
              with open(_gx_os.path.join(state, "t3os", "accent")) as f:
                  v = f.read().strip().lower()
              if _gx_re.fullmatch(r"#[0-9a-f]{6}", v):
                  return v
          except OSError:
              pass
          return "${accent}"

      def _gx_mix(hex_, t):
          return "#" + "".join("%02x" % int(int(hex_[i:i + 2], 16) * t + 0.5) for i in (1, 3, 5))

      _a = _gx_accent()
      _gx_tw.TabBarStyle._gx_accent = _a
      _deep = _gx_mix(_a, 0.14)
      _dim = _gx_mix(_a, 0.78)
      _ink = "${ink}"
      for _side in ("odd", "even"):
          getattr(c.colors.tabs, _side).bg = _ink
          getattr(c.colors.tabs, _side).fg = _a
          getattr(c.colors.tabs.selected, _side).bg = _a
          getattr(c.colors.tabs.selected, _side).fg = _ink
          getattr(c.colors.tabs.pinned, _side).bg = _ink
          getattr(c.colors.tabs.pinned, _side).fg = _a
          getattr(c.colors.tabs.pinned.selected, _side).bg = _a
          getattr(c.colors.tabs.pinned.selected, _side).fg = _ink
      def _gx_on_state(state):
          from qutebrowser.config import config as _gx_cfg
          active = state == Qt.ApplicationState.ApplicationActive
          a = _gx_tw.TabBarStyle._gx_accent
          for key in ("selected", "pinned.selected"):
              for side in ("odd", "even"):
                  _gx_cfg.instance.set_obj(f"colors.tabs.{key}.{side}.bg", a if active else "${ink}", save_yaml=False)
                  _gx_cfg.instance.set_obj(f"colors.tabs.{key}.{side}.fg", "${ink}" if active else a, save_yaml=False)

      def _gx_hook_focus():
          from qutebrowser.qt.gui import QGuiApplication
          app = QGuiApplication.instance()
          if app is None or getattr(app, "_gx_focus_hooked", False):
              return
          app._gx_focus_hooked = True
          app.applicationStateChanged.connect(_gx_on_state)
          _gx_on_state(app.applicationState())

      c.colors.tabs.indicator.start = _a
      c.colors.tabs.indicator.stop = _a
      c.colors.statusbar.insert.bg = _a
      c.colors.statusbar.passthrough.bg = _a
      c.colors.statusbar.private.bg = _deep
      c.colors.statusbar.command.private.bg = _deep
      c.colors.statusbar.caret.bg = _a
      c.colors.statusbar.caret.selection.bg = _a
      c.colors.statusbar.progress.bg = _a
      c.colors.statusbar.url.hover.fg = _a
      c.colors.statusbar.url.success.https.fg = _a
      c.colors.completion.category.bg = _a
      c.colors.completion.category.border.top = _a
      c.colors.completion.category.border.bottom = _a
      c.colors.completion.item.selected.bg = _deep
      c.colors.completion.item.selected.border.top = _a
      c.colors.completion.item.selected.border.bottom = _a
      c.colors.completion.item.selected.match.fg = _a
      c.colors.completion.match.fg = _a
      c.colors.completion.scrollbar.fg = _dim
      c.colors.hints.bg = _a
      c.colors.keyhint.suffix.fg = _a
      c.colors.messages.info.border = _a
      c.colors.prompts.border = "1px solid " + _a
      c.colors.prompts.selected.bg = _a
      c.colors.downloads.start.bg = _a
      c.colors.downloads.stop.bg = _a
      c.colors.contextmenu.selected.bg = _a

      from qutebrowser.mainwindow import mainwindow as _gx_mw
      from qutebrowser.qt.core import QObject, QEvent
      from qutebrowser.qt.gui import QPainter
      from qutebrowser.qt.widgets import QWidget, QApplication

      _GX_BORDER = 4


      class _GxFrame(QWidget):
          def __init__(self, win):
              super().__init__(win)
              self._win = win
              self.setAttribute(Qt.WidgetAttribute.WA_TransparentForMouseEvents)
              self.setAttribute(Qt.WidgetAttribute.WA_NoSystemBackground)
              self.setGeometry(win.rect())
              self.raise_()
              self.show()

          def _tabbar_bottom(self):
              tb = self._win.tabbed_browser.widget.tabBar()
              if not tb.isVisible():
                  return 0
              return tb.mapTo(self._win, QPoint(0, tb.height())).y()

          def paintEvent(self, e):
              if self._win.isFullScreen() or getattr(self._win, "_gx_alone", False):
                  return
              b = _GX_BORDER
              w, h = self.width(), self.height()
              top = self._tabbar_bottom()
              accent = getattr(_gx_tw.TabBarStyle, "_gx_accent", "#ffffff")
              ink = QColor(accent) if self._win.isActiveWindow() else QColor("${ink}")
              p = QPainter(self)
              p.fillRect(QRect(0, top, w, b), ink)
              p.fillRect(QRect(0, top, b, h - top), ink)
              p.fillRect(QRect(w - b, top, b, h - top), ink)
              p.fillRect(QRect(0, h - b, w, b), ink)
              p.end()


      class _GxWatch(QObject):
          def eventFilter(self, obj, e):
              t = e.type()
              frame = getattr(obj, "_gx_frame", None)
              if frame is None:
                  return False
              if t in (QEvent.Type.Resize, QEvent.Type.Show, QEvent.Type.LayoutRequest):
                  frame.setGeometry(obj.rect())
                  frame.raise_()
                  frame.update()
              elif t in (QEvent.Type.ActivationChange, QEvent.Type.WindowStateChange):
                  _gx_margins(obj)
                  frame.update()
                  obj.tabbed_browser.widget.tabBar().update()
              return False


      def _gx_margins(win):
          b = 0 if win.isFullScreen() or getattr(win, "_gx_alone", False) else _GX_BORDER
          win._vbox.setContentsMargins(0, 0, 0, b)
          stack = win.tabbed_browser.widget.findChild(QWidget, "qt_tabwidget_stackedwidget")
          if stack is not None:
              stack.setContentsMargins(b, b, b, 0)
          for side in (win.status, win._downloadview):
              side.setContentsMargins(b, 0, b, 0)


      def _gx_attach(win):
          old = getattr(win, "_gx_frame", None)
          if old is not None and type(old) is not _GxFrame:
              old.hide()
              old.deleteLater()
              old = None
          if old is None:
              win._gx_frame = _GxFrame(win)
          win.installEventFilter(_gx_watcher)
          _gx_margins(win)
          win._gx_frame.setGeometry(win.rect())
          win._gx_frame.raise_()
          win._gx_frame.update()


      def _gx_window_init(self, *args, **kwargs):
          type(self)._gx_base_init(self, *args, **kwargs)
          _gx_attach(self)
          _gx_watch()
          if getattr(QApplication.instance(), "_gx_hypr_events", None) is None:
              _gx_listen()

      if not hasattr(_gx_mw.MainWindow, "_gx_base_init"):
          _gx_mw.MainWindow._gx_base_init = _gx_mw.MainWindow.__init__
          _gx_mw.MainWindow.__init__ = _gx_window_init

      _gx_old = getattr(QApplication.instance(), "_gx_watcher", None)
      _gx_watcher = _GxWatch(QApplication.instance())
      if QApplication.instance() is not None:
          QApplication.instance()._gx_watcher = _gx_watcher

      def _gx_sync():
          style = _gx_tw.TabBarStyle
          for w in QApplication.topLevelWidgets():
              if type(w).__name__ != "MainWindow":
                  continue
              tb = w.tabbed_browser.widget.tabBar()
              live_style, live_bar, live_win = type(tb._our_style), type(tb), type(w)
              if live_style is not style:
                  for name in ("drawControl", "_get_icon_rect", "_tab_layout", "_draw_icon"):
                      setattr(live_style, name, getattr(style, name))
              if live_bar is not _gx_tw.TabBar:
                  live_bar.initStyleOption = _gx_tw.TabBar.initStyleOption
              if live_win is not _gx_mw.MainWindow and not hasattr(live_win, "_gx_base_init"):
                  live_win._gx_base_init = live_win.__init__
                  live_win.__init__ = _gx_window_init
              if _gx_old is not None:
                  w.removeEventFilter(_gx_old)
              _gx_attach(w)
              tb.update()
              w._gx_frame.update()

      def _gx_hypr(name):
          sig = _gx_os.environ.get("HYPRLAND_INSTANCE_SIGNATURE")
          run = _gx_os.environ.get("XDG_RUNTIME_DIR")
          return _gx_os.path.join(run, "hypr", sig, name) if sig and run else None

      def _gx_clients():
          import json, socket
          path = _gx_hypr(".socket.sock")
          if path is None:
              return []
          try:
              with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                  s.settimeout(0.5)
                  s.connect(path)
                  s.sendall(b"j/clients")
                  data = b""
                  while chunk := s.recv(65536):
                      data += chunk
              return json.loads(data)
          except (OSError, ValueError):
              return []

      def _gx_alone_update():
          clients = _gx_clients()
          if not clients:
              return
          pid = _gx_os.getpid()
          tiled = {}
          for c in clients:
              if c.get("mapped", True) and not c.get("hidden") and not c.get("floating"):
                  ws = c["workspace"]["id"]
                  tiled[ws] = tiled.get(ws, 0) + 1
          mine = [c for c in clients if c.get("pid") == pid]
          for w in QApplication.topLevelWidgets():
              if type(w).__name__ != "MainWindow" or getattr(w, "_gx_frame", None) is None:
                  continue
              match = [c for c in mine if c.get("title") == w.windowTitle()] or mine[:1]
              alone = bool(match) and not match[0].get("floating") and tiled.get(match[0]["workspace"]["id"], 0) == 1
              if alone != getattr(w, "_gx_alone", False):
                  w._gx_alone = alone
                  _gx_margins(w)
                  w._gx_frame.update()

      def _gx_listen():
          from qutebrowser.qt.network import QLocalSocket
          from qutebrowser.qt.core import QTimer
          app = QApplication.instance()
          path = _gx_hypr(".socket2.sock")
          if app is None or path is None:
              return
          old = getattr(app, "_gx_hypr_events", None)
          if old is not None:
              old.abort()
              old.deleteLater()
          sock = QLocalSocket(app)
          app._gx_hypr_events = sock
          later = QTimer(sock)
          later.setSingleShot(True)
          later.setInterval(40)
          later.timeout.connect(_gx_alone_update)
          relevant = (b"openwindow>>", b"closewindow>>", b"movewindow", b"changefloatingmode>>", b"workspace", b"fullscreen>>", b"activewindowv2>>")
          def read():
              while sock.canReadLine():
                  if bytes(sock.readLine()).startswith(relevant):
                      later.start()
          sock.readyRead.connect(read)
          sock.disconnected.connect(lambda: QTimer.singleShot(2000, _gx_listen))
          sock.connectToServer(path)
          later.start()

      _gx_sync()
      _gx_listen()
      from qutebrowser.qt.core import QTimer as _gx_timer
      _gx_timer.singleShot(0, _gx_sync)

      def _gx_watch():
          from qutebrowser.qt.core import QFileSystemWatcher
          from qutebrowser.utils import objreg, message
          app = QApplication.instance()
          if app is None:
              return
          state = _gx_os.environ.get("XDG_STATE_HOME") or _gx_os.path.expanduser("~/.local/state")
          folder = _gx_os.path.join(state, "t3os")
          stamp = _gx_os.path.join(folder, "qute-reload")
          _gx_os.makedirs(folder, exist_ok=True)
          def mtime():
              try:
                  return _gx_os.path.getmtime(stamp)
              except OSError:
                  return 0
          if not hasattr(app, "_gx_stamp"):
              app._gx_stamp = mtime()
          def apply():
              m = mtime()
              if m == app._gx_stamp and _gx_accent() == _gx_tw.TabBarStyle._gx_accent:
                  return
              app._gx_stamp = m
              try:
                  objreg.get("config-commands", from_command=True).config_source()
              except Exception as e:
                  message.error("t3os reload: %s" % e)
          app._gx_apply = apply
          if getattr(app, "_gx_files", None) is not None:
              return
          watcher = QFileSystemWatcher([folder])
          watcher.directoryChanged.connect(lambda _p: _gx_timer.singleShot(150, lambda: app._gx_apply()))
          app._gx_files = watcher

      _gx_watch()
    '';

    programs.qutebrowser.settings = {
      fonts = {
        default_size = lib.mkForce "${toString g.label.size}px";
        tabs.selected = "11px Departure Mono";
        tabs.unselected = "11px Departure Mono";
        statusbar = "bold default_size default_family";
        hints = "bold default_size default_family";
        completion.category = "bold default_size default_family";
        prompts = "default_size default_family";
      };

      tabs = {
        indicator.width = 0;
        favicons.scale = 3.2;
        title.alignment = "left";
        title.format = "{audio}{current_title}";
        title.format_pinned = "{audio}";
      };

      hints = { border = "1px solid ${ink}"; radius = 2; };
      prompt.radius = 4;
      completion = { scrollbar.width = 8; scrollbar.padding = 0; };

      colors = {
        tabs = {
          bar.bg = ink;
          indicator = { error = danger; system = "rgb"; };
        };

        statusbar = {
          normal = { bg = ground; fg = cream; };
          insert.fg = ink;
          passthrough.fg = ink;
          private.fg = cream;
          command = { bg = ground; fg = cream; private.fg = cream; };
          caret = { fg = ink; selection.fg = ink; };
          url = {
            fg = cream;
            success.http.fg = dimCream;
            warn.fg = warn;
            error.fg = danger;
          };
        };

        completion = {
          fg = cream;
          odd.bg = ground;
          even.bg = ground;
          category.fg = ink;
          item.selected.fg = cream;
          scrollbar.bg = ground;
        };

        hints = { fg = ink; match.fg = cream; };
        keyhint = { bg = ground; fg = cream; };

        messages = {
          info = { bg = ground; fg = cream; };
          warning = { bg = warn; fg = ink; border = warn; };
          error = { bg = danger; fg = ink; border = danger; };
        };

        prompts = { bg = ground; fg = cream; selected.fg = ink; };

        downloads = {
          bar.bg = ground;
          start.fg = ink;
          stop.fg = ink;
          system = { bg = "rgb"; fg = "rgb"; };
          error = { bg = danger; fg = ink; };
        };

        contextmenu = {
          menu = { bg = ground; fg = cream; };
          selected.fg = ink;
          disabled = { bg = ground; fg = dimCream; };
        };

        tooltip = { bg = ground; fg = cream; };
      };
    };
  };
}
