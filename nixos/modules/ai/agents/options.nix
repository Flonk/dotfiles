{ lib, ... }:
let
  inherit (lib) mkOption types;
  models = types.enum [
    "haiku"
    "sonnet"
    "opus"
  ];
in
{
  options.t3os.agents = mkOption {
    default = { };
    description = "Claude agents, declared by modules or configs. Each publishes agent/<name>-<whoami.suffix>/{meta,state} on the bus (just <name> on a host without a suffix).";
    type = types.attrsOf (
      types.submodule (
        { name, ... }:
        {
          options = {
            model = mkOption { type = models; };
            description = mkOption {
              type = types.str;
              default = name;
            };
            mode = mkOption {
              type = types.enum [
                "remote"
                "headless"
              ];
              default = "headless";
              description = "remote: a long-running --remote-control service reachable from claude.ai. headless: no daemon, `t3os agent ask` resumes its session per message.";
            };
            cwd = mkOption {
              type = types.nullOr types.str;
              default = null;
              description = "Working directory; defaults to ~/.local/state/t3os/agents/<name>.";
            };
            prompt = mkOption {
              type = types.lines;
              default = "";
              description = "Appended to the system prompt. Several definitions are joined, so a host can extend an agent's prompt.";
            };
            commands = mkOption {
              type = types.nullOr (types.listOf (types.strMatching "[a-z0-9][a-z0-9 -]*"));
              default = null;
              example = [ "t3os twitch" ];
              description = "Command prefixes the agent may run, enforced by a PreToolUse guard (Bash is its only tool). null means full access.";
            };
            subagents = mkOption {
              type = types.listOf models;
              default = [ ];
              description = "Models this agent may spawn subagents on (full-access agents only).";
            };
            staleAfter = mkOption {
              type = types.nullOr types.ints.positive;
              default = 1440;
              description = "Minutes without a message after which the next ask or attach starts a fresh session (headless agents). null keeps one session forever.";
            };
            bar = mkOption {
              type = types.bool;
              default = true;
              description = "Show the agent in the bar. It announces itself on the bus either way.";
            };
            icon = mkOption {
              type = types.str;
              default = lib.toUpper (builtins.substring 0 5 name);
              description = "Label of up to five characters shown for the agent in the bar.";
            };
          };
        }
      )
    );
  };

  config.t3os.bus.messages = {
    "agent/+/meta" = {
      retain = true;
      summary = "Who an agent is, for the bar's agent chips.";
      data = {
        name = "string";
        installation = "string";
        model = "string";
        mode = "string";
        description = "string";
        icon = "string";
        full = "boolean";
        bar = "boolean?";
      };
      text = "{name} on {installation}";
      detail = "{model}, {mode}[, full access{full?}]: {description}";
      icon = "󰚩";
      examples = [
        {
          topic = "agent/hetzner-hznr/meta";
          data = {
            name = "opus";
            installation = "claude-hetzner";
            model = "opus";
            mode = "remote";
            description = "general agent on hetzner";
            icon = "HZNR";
            full = true;
          };
        }
      ];
    };
    "agent/+/state" = {
      retain = true;
      summary = "What an agent is doing, for the bar's agent chips and as a notification.";
      data = {
        state = "online|thinking|heavy|waiting|offline";
        subagents = "integer";
      };
      level = {
        by = "state";
        cases.waiting = "warn";
        default = "info";
      };
      text = {
        by = "state";
        cases = {
          online = "Ready for work!";
          thinking = "On it.";
          heavy = "Fanning out...";
          waiting = "Hey! Listen!";
          offline = "Goodbye.";
        };
      };
      detail = {
        by = "state";
        cases = {
          online = "{topic.1} is idle.";
          thinking = "{topic.1} is working.";
          heavy = "{topic.1} is running {subagents} {subagents|plural:subagent}.";
          waiting = "{topic.1} needs input.";
          offline = "{topic.1} went offline.";
        };
      };
      icon = "󰚩";
      examples = [
        {
          topic = "agent/flo-chonkler-opus/state";
          data = {
            state = "online";
            subagents = 0;
          };
        }
        {
          topic = "agent/flo-chonkler-opus/state";
          data = {
            state = "thinking";
            subagents = 0;
          };
        }
        {
          topic = "agent/flo-chonkler-opus/state";
          data = {
            state = "heavy";
            subagents = 2;
          };
        }
        {
          topic = "agent/hetzner-hznr/state";
          data = {
            state = "waiting";
            subagents = 0;
          };
        }
        {
          topic = "agent/hetzner-hznr/state";
          data = {
            state = "offline";
            subagents = 0;
          };
        }
      ];
    };
  };
}
