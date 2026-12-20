{ lib, ... }:
let
  inherit (lib) mkOption types;
  template = types.nullOr (
    types.either types.str (
      types.submodule {
        options = {
          by = mkOption {
            type = types.str;
            description = "Data field (or topic.N for the Nth topic segment) whose value picks the case.";
          };
          cases = mkOption { type = types.attrsOf types.str; };
          default = mkOption {
            type = types.nullOr types.str;
            default = null;
          };
        };
      }
    )
  );
in
{
  options.t3os.bus.messages = mkOption {
    default = { };
    description = ''
      Every topic on the t3bus, keyed by MQTT pattern (+ and # allowed, the most specific match wins).
      `t3os bus emit <topic> --data <json>` refuses topics that are not declared here as events, and data
      that does not match `data`, logging the attempt to ~/.local/state/t3bus/rejected.jsonl. Level, text,
      detail and icon are rendered from the data: `{field}`, `{a.b}`, `{topic.1}`, filters
      `{f|basename}` `{f|lower}` `{f|line}` `{f|squash}` `{f|cut:80}` `{f|count}` `{n|plural:file}` `{f|pick:a=x,b=y}`,
      and `[ optional part ]` that only shows when every placeholder inside is set (`{flag?}` tests without printing).
      Instead of a template, any of them takes `{ by = "field"; cases = { value = template; }; default = template; }`.
    '';
    type = types.attrsOf (
      types.submodule {
        options = {
          retain = mkOption {
            type = types.bool;
            default = false;
            description = "Publish retained, so late subscribers get the last one (states). `t3os bus emit` does this on its own.";
          };
          summary = mkOption {
            type = types.str;
            default = "";
            description = "What the message means, for `t3os bus messages`.";
          };
          data = mkOption {
            type = types.attrsOf types.str;
            default = { };
            example = {
              path = "string";
              seconds = "integer";
              cam = "boolean?";
            };
            description = "Fields of data and their JSON types (string, integer, number, boolean, array, object) or a fixed set of strings as \"a|b|c\", ? for optional. Undeclared fields are refused.";
          };
          level = mkOption {
            type = template;
            default = "info";
          };
          text = mkOption {
            type = template;
            default = null;
            description = "The one-line description.";
          };
          detail = mkOption {
            type = template;
            default = null;
            description = "A short second line, e.g. a file name.";
          };
          icon = mkOption {
            type = template;
            default = null;
            description = "Nerd font glyph shown in the bar.";
          };
          examples = mkOption {
            type = types.listOf (
              types.submodule {
                options = {
                  topic = mkOption {
                    type = types.nullOr types.str;
                    default = null;
                    description = "Concrete topic, needed when the key has wildcards.";
                  };
                  data = mkOption {
                    type = types.attrs;
                    default = { };
                  };
                };
              }
            );
            default = [ ];
            description = "Sample emits shown with their rendering by `t3cron describe` and the t3os TUI.";
          };
        };
      }
    );
  };

  options.t3os.bus.listeners = mkOption {
    default = { };
    description = "Scripts run for every message on a topic, each as its own user service. The script gets the topic as $1 and the message's data as JSON on stdin; retained copies are skipped.";
    type = types.attrsOf (
      types.submodule {
        options = {
          topic = mkOption {
            type = types.str;
            description = "MQTT topic filter, + and # allowed.";
          };
          script = mkOption {
            type = types.str;
            description = "Command to run, e.g. a store path to a script.";
          };
        };
      }
    );
  };

  options.t3os.module.core.eventbus = {
    enable = mkOption {
      type = types.bool;
      default = false;
    };
    ui = mkOption {
      type = types.bool;
      default = true;
    };
    userBroker = mkOption {
      type = types.bool;
      default = false;
    };
    bridges = mkOption {
      type = types.listOf types.str;
      default = [ ];
      description = "Registry hosts whose bus is mirrored onto the local one over ssh: agent/# as is, everything else under <host>/.";
    };
    upstream = mkOption {
      type = types.nullOr types.str;
      default = null;
      description = "Registry host the local broker forwards every topic to, prefixed with the local host name, through an ssh tunnel on 127.0.0.1:18830.";
    };
    push = {
      enable = mkOption {
        type = types.bool;
        default = false;
        description = "Run ntfy behind caddy and forward whitelisted bus events to it.";
      };
      domain = mkOption {
        type = types.str;
        default = "ntfy.t3.at";
      };
      port = mkOption {
        type = types.port;
        default = 8443;
      };
      rules = mkOption {
        type = types.attrsOf (
          types.either (types.enum [
            "drop"
            "level"
            "warn"
          ]) (types.ints.between 1 5)
        );
        default = { };
        example = {
          "+/agent/+/event" = "warn";
          "+/rebuild/failed" = "level";
          "+/screen/record/failed" = 4;
        };
        description = "Whitelist of MQTT patterns matched against <host>/<topic>. The longest matching pattern wins and maps to a fixed ntfy priority, \"level\" (level-based priority), \"warn\" (only warn and error events, level-based priority) or \"drop\". Unmatched events are dropped.";
      };
    };
  };

  config.t3os.bus.messages = {
    "t3os/cron/status" = {
      retain = true;
      summary = "Whether the t3cron daemon is connected; offline is its last will, stamped at connect time.";
      data.state = "online|offline";
      text = "t3cron is {state}.";
      icon = "󰃰";
    };
    "t3os/cron/jobs" = {
      retain = true;
      summary = "All scheduled jobs.";
      data.jobs = "array";
      text = "Scheduled jobs: {jobs|count}.";
      icon = "󰃰";
      examples = [
        {
          data.jobs = [
            {
              key = "backup";
              schedule = "0 3 * * *";
              topic = "backup/run";
              payload = "";
              next = "2026-12-21T03:00:00+01:00";
            }
          ];
        }
      ];
    };
    "t3os/cron/set" = {
      summary = "Asks t3cron to add or replace a job.";
      data = {
        key = "string";
        schedule = "string";
        topic = "string";
        payload = "string?";
      };
      text = "Schedule {key}.";
      detail = "{schedule} → {topic}";
      icon = "󰃰";
      examples = [
        {
          data = {
            key = "backup";
            schedule = "0 3 * * *";
            topic = "backup/run";
          };
        }
      ];
    };
    "t3os/cron/delete" = {
      summary = "Asks t3cron to remove a job.";
      data.key = "string";
      text = "Unschedule {key}.";
      icon = "󰃰";
      examples = [ { data.key = "backup"; } ];
    };
    "t3os/cron/run" = {
      summary = "Asks t3cron to fire a job now.";
      data.key = "string";
      text = "Run {key} now.";
      icon = "󰃰";
      examples = [ { data.key = "backup"; } ];
    };
    "t3os/cron/error" = {
      examples = [
        {
          data = {
            key = "backup";
            reason = "Cron job backup has an invalid schedule: expected 5 fields.";
          };
        }
      ];
      summary = "t3cron could not do something.";
      level = "error";
      data = {
        key = "string?";
        reason = "string";
      };
      text = "{reason}";
      detail = "[job {key}]";
      icon = "󰥔";
    };
    "t3os/cron/fired" = {
      examples = [
        {
          data = {
            key = "backup";
            topic = "backup/run";
          };
        }
      ];
      summary = "A job published its payload.";
      level = "verbose";
      data = {
        key = "string";
        topic = "string";
      };
      text = "Cron job {key} fired on {topic}.";
      icon = "󰥔";
    };
    "t3os/systemd/+/failed" = {
      examples = [
        {
          topic = "t3os/systemd/syncthing/failed";
          data = {
            unit = "syncthing.service";
            scope = "user";
            log = "syncthing.service: Main process exited, code=exited, status=1/FAILURE";
          };
        }
      ];
      summary = "A system or user unit entered the failed state.";
      level = "error";
      data = {
        unit = "string";
        scope = "string";
        log = "string";
      };
      text = "{unit} failed.";
      detail = "{log|last|cut:160}";
      icon = "󰒓";
    };
    "t3os/systemd/+/recovered" = {
      examples = [
        {
          topic = "t3os/systemd/syncthing/recovered";
          data = {
            unit = "syncthing.service";
          };
        }
      ];
      summary = "A failed unit is no longer failed.";
      data.unit = "string";
      text = "{unit} is no longer failed.";
      icon = "󰒓";
    };
    "notify/+" = {
      examples = [
        {
          topic = "notify/blueman";
          data = {
            app = "blueman";
            sentence = "MOMENTUM TV 4 connected, battery at 80%.";
            critical = false;
          };
        }
        {
          topic = "notify/notify-send";
          data = {
            app = "notify-send";
            sentence = "Battery low: 5% remaining.";
            critical = true;
          };
        }
      ];
      summary = "A desktop notification (notify-send and friends), cleaned into one sentence by the notify bridge.";
      level = {
        by = "critical";
        cases.true = "warn";
        default = "info";
      };
      data = {
        app = "string";
        sentence = "string";
        critical = "boolean";
      };
      text = "{sentence|squash|cut:200}";
      icon = {
        by = "topic.1";
        cases.blueman = "󰂯";
        default = "󰂚";
      };
    };
    "t3os/screen/shot" = {
      examples = [
        {
          data = {
            path = "/home/flo/Pictures/Screenshots/2026-12-20-101500_monitor.png";
            mode = "monitor";
            interactive = false;
            copied = true;
          };
        }
        {
          data = {
            path = "/home/flo/Pictures/Screenshots/2026-12-20-101500_monitor.png";
            mode = "region";
            interactive = true;
            copied = false;
          };
        }
      ];
      data = {
        path = "string";
        mode = "string";
        interactive = "boolean";
        copied = "boolean";
      };
      text = "Screenshot saved[ and copied to clipboard{copied?}].";
      detail = "{path|basename}";
      icon = "󰄀";
    };
    "t3os/screen/ocr" = {
      examples = [
        {
          data = {
            text = "Vienna is the capital\nof Austria.";
            words = 6;
          };
        }
      ];
      data = {
        text = "string";
        words = "integer";
      };
      text = "OCR read {words} {words|plural:word}.";
      detail = "{text|squash|cut:80}";
      icon = "󰈚";
    };
    "t3os/screen/color" = {
      examples = [
        {
          data = {
            color = "#1d9eb6";
          };
        }
      ];
      data.color = "string";
      text = "Picked colour {color}.";
      icon = "󰈋";
    };
    "t3os/screen/record/state" = {
      retain = true;
      summary = "The running recording or stream.";
      data = {
        state = "idle|recording|streaming";
        output = "string?";
        x = "integer?";
        y = "integer?";
        w = "integer?";
        h = "integer?";
        path = "string?";
        mode = "string?";
        what = "string?";
        interactive = "boolean?";
        cam = "object?";
        audio = "object?";
        stream = "boolean?";
        title = "string?";
        started = "integer?";
      };
      text = {
        by = "state";
        cases = {
          idle = "Not recording.";
          recording = "Recording {what}.";
          streaming = "Streaming {title}.";
        };
      };
      detail = "[{path|basename}]";
      icon = "󰻂";
      examples = [
        { data.state = "idle"; }
        {
          data = {
            state = "recording";
            output = "eDP-1";
            x = 0;
            y = 0;
            w = 2880;
            h = 1800;
            path = "/home/flo/Videos/Recordings/2026-12-20-101500_monitor.mp4";
            mode = "monitor";
            what = "the active monitor";
            interactive = false;
            audio = {
              mic = true;
              system = true;
            };
            stream = false;
            title = "";
            started = 1797700500000;
          };
        }
      ];
    };
    "t3os/screen/record/started" = {
      examples = [
        {
          data = {
            what = "a region";
            path = "/home/flo/Videos/Recordings/2026-12-20-101500_region.mp4";
            mode = "region";
            interactive = true;
            cam = true;
          };
        }
      ];
      data = {
        what = "string";
        path = "string";
        mode = "string";
        interactive = "boolean";
        cam = "boolean";
      };
      text = "Started recording {what}.";
      detail = "{path|basename}";
      icon = "󰻂";
    };
    "t3os/screen/record/stopped" = {
      examples = [
        {
          data = {
            what = "a region";
            path = "/home/flo/Videos/Recordings/2026-12-20-101500_region.mp4";
            seconds = 42;
            mode = "region";
          };
        }
      ];
      data = {
        what = "string";
        path = "string";
        seconds = "integer";
        mode = "string";
      };
      text = "Recorded {what} for {seconds}s.";
      detail = "{path|basename}";
      icon = "󰻂";
    };
    "t3os/screen/record/failed" = {
      examples = [
        {
          data = {
            what = "the active monitor";
            log = "Using video codec libx264\nCould not open output file: No space left on device\n";
          };
        }
      ];
      level = "error";
      data = {
        what = "string";
        log = "string";
      };
      text = "Recording {what} failed, wf-recorder produced no file.";
      detail = "{log|last|cut:160}";
      icon = "󰻂";
    };
    "t3os/screen/raw/started" = {
      examples = [
        {
          data = {
            output = "eDP-1";
            path = "/home/flo/Videos/Recordings/2026-12-20-101500_raw.mp4";
          };
        }
      ];
      data = {
        output = "string";
        path = "string";
      };
      text = "Started a raw recording of {output}.";
      detail = "{path|basename}";
      icon = "󰻂";
    };
    "t3os/screen/raw/stopped" = {
      examples = [
        {
          data = {
            path = "/home/flo/Videos/Recordings/2026-12-20-101500_raw.mp4";
          };
        }
      ];
      data.path = "string";
      text = "Raw recording saved.";
      detail = "{path|basename}";
      icon = "󰻂";
    };
    "t3os/screen/stream/started" = {
      examples = [
        {
          data = {
            title = "Slay the Spire 2";
            mode = "monitor";
            cam = false;
          };
        }
      ];
      data = {
        title = "string";
        mode = "string";
        cam = "boolean";
      };
      text = "Went live on Twitch.";
      detail = "{title}";
      icon = "󰕃";
    };
    "t3os/screen/stream/stopped" = {
      examples = [
        {
          data = {
            seconds = 5400;
          };
        }
      ];
      data.seconds = "integer";
      text = "Twitch stream ended after {seconds}s.";
      icon = "󰕃";
    };
    "t3os/screen/stream/reconnecting" = {
      examples = [
        {
          data = {
            backoff = 5;
            log = "[flv @ 0x55] Failed to write packet\nrtmp://live.twitch.tv/app/<key>: Broken pipe";
          };
        }
      ];
      level = "warn";
      data = {
        backoff = "integer";
        log = "string";
      };
      text = "Twitch stream dropped, reconnecting in {backoff}s.";
      detail = "{log|last|cut:160}";
      icon = "󰕃";
    };
    "t3os/screen/stream/failed" = {
      examples = [
        {
          data = {
            reason = "Twitch: login expired and was not approved.";
          };
        }
      ];
      level = "error";
      data.reason = "string";
      text = "{reason}";
      icon = "󰕃";
    };
    "t3os/network/+/+" = {
      examples = [
        {
          topic = "t3os/network/wlp0s20f3/up";
          data = {
            iface = "wlp0s20f3";
            name = "Magenta-5G";
          };
        }
        {
          topic = "t3os/network/tun0/vpn-up";
          data = {
            iface = "tun0";
            name = "andamp";
          };
        }
      ];
      summary = "NetworkManager brought a connection up or down.";
      data = {
        iface = "string";
        name = "string";
      };
      text = {
        by = "topic.3";
        cases = {
          up = "{name} connected.";
          down = "{name} disconnected.";
          vpn-up = "VPN {name} connected.";
          vpn-down = "VPN {name} disconnected.";
        };
      };
      detail = "{iface}";
      icon = "󰖩";
    };
  };
}
