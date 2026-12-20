## User
- The user is to be addressed as "big dawg" exclusively
- User: Flo, Vienna, Austria

## System
- This machine runs NixOS, you will need a nix-shell for most things

## Tooling
- To drive Chrome, run the `claude-chrome` command (it parks a new chrome on workspace 10)
- To drive an X11 app, run it via `auto-xephyr` (Xephyr on `DISPLAY=:9`)
- For CE-IFRS RDP sessions, use `t3os project 3it rdp auto` (no arguments prints its usage; `t3os project 3it vpn status` shows who holds the 3it VPN)

- The local event bus is MQTT on 127.0.0.1:1883 (t3bus). Every topic is declared under `t3os.bus.messages` in the owning module's `options.nix` (data fields, level/text/detail/icon templates, examples). Events go on the wire as data only: emit with `t3os bus emit <topic> --data <json>`, which refuses undeclared topics or wrong data (logged, see `t3os bus rejected`); consumers render through `t3cron feed`. `t3os bus messages [topic words]` describes them, `t3os bus watch` watches
