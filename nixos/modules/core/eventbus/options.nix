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
          kind = mkOption {
            type = types.enum [
              "event"
              "state"
              "command"
            ];
            default = "event";
            description = "event: a live, rendered notification. state: a retained bare value, never shown as a notification. command: a request to a daemon.";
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
            description = "Fields of data and their JSON types (string, integer, number, boolean, array, object), ? for optional. Undeclared fields are refused.";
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
          value = mkOption {
            type = types.str;
            default = "";
            description = "For state and command topics: what the bare payload holds.";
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
}
