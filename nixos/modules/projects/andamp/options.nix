{ lib, ... }:
let
  inherit (lib) mkOption types;
in
{
  options.t3os.module.projects.andamp = {
    enable = mkOption {
      type = types.bool;
      default = false;
    };
    CEFKM = mkOption {
      type = types.bool;
      default = false;
    };
    CEIFRS = mkOption {
      type = types.bool;
      default = false;
    };
    crdpBackend = mkOption {
      type = types.enum [
        "xephyr"
        "xvfb"
      ];
      default = "xephyr";
    };
    crdpTransactionIdle = mkOption {
      type = types.ints.positive;
      default = 180;
      description = "Seconds a crdp transaction may sit without a command before it ends.";
    };
    doubletunnel = mkOption {
      type = types.bool;
      default = false;
    };
    crdpPackage = mkOption {
      type = types.nullOr types.package;
      default = null;
      internal = true;
    };
    vpn3itPriority = mkOption {
      type = types.bool;
      default = false;
      description = "This installation wins the 3it VPN: it asks other hosts holding it to release instead of refusing to connect.";
    };
  };

  config.t3os.bus.messages = {
    "project/3it/vpn/release" = {
      summary = "A priority host asks the holder to drop the 3it VPN.";
      data.host = "string";
      text = "{host} wants the 3it VPN.";
      icon = "󰌾";
      examples = [ { data.host = "chonkler"; } ];
    };
    "project/3it/vpn/state" = {
      retain = true;
      summary = "The 3it VPN on this host; released is the moment it was handed to a priority host.";
      data = {
        state = "free|connecting|held|released";
        through = "string?";
        who = "string?";
      };
      level = {
        by = "state";
        cases.released = "warn";
        default = "info";
      };
      text = {
        by = "state";
        cases = {
          free = "3it VPN disconnected.";
          connecting = "Connecting 3it VPN[ through {through}].";
          held = "3it VPN connected[ through {through}].";
          released = "Released 3it VPN for {who}.";
        };
      };
      icon = "󰖂";
      examples = [
        {
          data = {
            state = "connecting";
            through = "andamp";
          };
        }
        { data.state = "held"; }
        { data.state = "free"; }
        {
          data = {
            state = "released";
            who = "chonkler";
          };
        }
      ];
    };
    "project/3it/rdp/state" = {
      retain = true;
      summary = "Who has the crdp screen.";
      data = {
        state = "off|free|busy|held|yours";
        holder = "string";
        waiting = "integer";
      };
      text = {
        by = "state";
        cases = {
          off = "crdp is not running[, {waiting} waiting{waiting?}].";
          free = "crdp is free[, {waiting} waiting{waiting?}].";
          busy = "crdp is running a command[, {waiting} waiting{waiting?}].";
          held = "{holder} holds the crdp screen[, {waiting} waiting{waiting?}].";
          yours = "You hold the crdp screen[, {waiting} waiting{waiting?}].";
        };
      };
      icon = "󰢹";
      examples = [
        {
          data = {
            state = "held";
            holder = "ceifrs-agent";
            waiting = 2;
          };
        }
        {
          data = {
            state = "free";
            holder = "";
            waiting = 0;
          };
        }
      ];
    };
  };
}
