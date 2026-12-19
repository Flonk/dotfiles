# t3-desktop

A complete Hyprland desktop: hyprland + hy3, quickshell bar and lockscreen, vicinae launcher, a headless notification server in quickshell, fcitx5 input-method switching, stylix theming, a plain greetd tty login with boot autologin behind the quickshell login lock, a Plymouth splash, and a matching GRUB theme.

## Layout

- `src/login/` — greetd: autologin on boot, agreety tty login after a logout
- `src/grub/` — GRUB theme asset generator and QEMU preview
- `src/hyprland/` — hyprland session config, keybindings, styling
- `src/i18n/` — fcitx5 input-method switching (`t3-desktop-i18n` CLI)
- `src/quickshell/` — bar and lockscreen (QML)
- `src/vicinae/` — launcher service and binds
- `t3-desktop-options.nix` — every `programs.t3-desktop.*` option and its default
- `stylix.nix` — stylix theming for the session
- `home.nix` / `system.nix` — entry points importing the above; they also map `t3os.module.desktop.t3-desktop.enable` onto `programs.t3-desktop.*`
- `packages.nix` — the `t3-desktop` package, exposed as `packages.x86_64-linux` of the nixos flake

## Wiring

`home.nix` and `system.nix` are imported from `nixos/flake.nix` (right after the stylix modules), not from `config/{users,hosts}/common.nix`: hyprland settings and window rules merge in module order, so keeping this position keeps their order stable.

All options live in `t3-desktop-options.nix`; vicinae and stylix theming default to on with the hyprland session, i18n is opt-in.

## Development

```bash
just dev [tab]     # unified dev window: grub, plymouth, lock and desktop tabs
nix-shell          # dev shell with quickshell, go, grub tooling (or direnv)
just qs-run        # run the quickshell bar from the repo
just qs-dev        # hot-reload QML on save
just grub-dev      # preview the GRUB theme in QEMU
just shader-dev    # live-iterate a lockscreen shader
```

### `just dev`

One window at 1920×1200, fit to the stage: a sidebar (tabs, the current tab's few controls, and the log) next to the stage. Accent comes from the live `~/.local/state/t3os/accent`.

- **desktop**: the whole screen with the live haze wallpaper, chrome and header; twitch mode toggle
- **lock**: the real `LockSurface` (boot login and screen lock: fog, clock and prompt for the first scene slot, then the yamp scenes) with the shader dev panel; auth is faked, `t3-desktop` unlocks, anything else fails
- **grub**: a BIOS ISO built from `generate-assets.sh` booted in headless QEMU (`dev/grub.sh`), mirrored via QMP screendumps and fed keys
- **plymouth**: the boot splash, the same frame plus the pulsing dots

Shader and GRUB sources are watched and rebuilt automatically; build output lands in the log pane. Click a pane to give it keyboard focus.

Keys: `Ctrl+1..5` tabs, `Ctrl+R` reload tab, `Ctrl+Shift+R` reload all, `Ctrl+L` log, `Ctrl+D` dock left/bottom. Desktop tab: `Ctrl`+scroll or pinch to zoom, scroll, `Shift`+scroll or left/middle drag to pan, double-click or `Ctrl+0` to fit, `Ctrl+=`/`Ctrl+-` to step.

IPC: `quickshell ipc --path src/quickshell/shell/dev.qml call dev state` (also `tab <name>`, `dock left|bottom`, `zoom <z>` with 0 = fit, `twitch true|false`, `reload`).
