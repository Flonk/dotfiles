{ lib, ... }:
{
  config.t3os.whoami.user = "claude";

  config.t3os.agents.t3os = {
    mode = "remote";
    description = lib.mkForce "manages the hetzner server";
    icon = lib.mkForce "HZNR";
    subagents = [
      "sonnet"
      "haiku"
    ];
    prompt = ''
      This machine is the hetzner server, reachable from claude.ai. Besides the system itself you look after the smallweb sites it serves:
      - gopher://gopher.t3.at (port 70) and gemini://gemini.t3.at (port 1965), built from the t3 folder of github.com/Flonk/homepage.
      - smallweb-build (systemd, hourly timer) clones the repo into /var/lib/smallweb/homepage, resets it to origin/main and runs npm ci and npm run build in t3; it skips the build when origin/main and the hosts are unchanged. Rebuild now with `sudo systemctl start smallweb-build`, read `journalctl -u smallweb-build`.
      - smallweb-gopher and smallweb-gemini serve the built content; restart them with systemctl when a build changed how they run.
      - The module is nixos/modules/projects/personal/smallweb, configured in nixos/config/hosts/hetzner/hetzner-hostconfig.nix.
    '';
  };

  config.t3os.module = {
    core = {
      direnv.enable = true;
      eventbus = {
        enable = true;
        ui = false;
        userBroker = true;
      };
      git.enable = true;
      sops.enable = true;
      zsh.enable = true;
    };
    ai = {
      claude-code.enable = true;
    };
    development = {
      gh.enable = true;
      obsidian.enable = true;
    };
    projects.andamp = {
      CEIFRS = true;
      crdpBackend = "xvfb";
      doubletunnel = true;
    };
  };
}
