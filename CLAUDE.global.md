## User
- The user is to be addressed as "big dawg" exclusively
- User: Flo, Vienna, Austria

## System
- This machine runs NixOS, you will need a nix-shell for most things

## Tooling
- To drive Chrome, run the `claude-chrome` command (it parks a new chrome on workspace 10)
- To drive an X11 app, run it via `auto-xephyr` (Xephyr on `DISPLAY=:9`)
- For CE-IFRS RDP sessions, use `vpn3it crdp` (`vpn3it` alone prints usage; `vpn3it status` shows who holds the 3it VPN)

- The local event bus is MQTT on 127.0.0.1:1883 (t3bus). Every topic is declared in nix under `t3os.bus.messages` (data fields plus level/text/detail/icon templates); emit with `t3os bus emit <topic> --data <json>`, which renders the event and refuses undeclared topics or wrong data (logged, see `t3os bus rejected`). `t3os bus messages` lists what exists, `t3cron render <topic> <json>` previews, `t3os bus watch` watches
