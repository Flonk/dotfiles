{
  pkgs,
  config,
  lib,
  ...
}:
let
  cfg = config.t3os.module.leisure.reaper;
  versions = lib.importJSON ./versions.json;
  jq = "${pkgs.jq}/bin/jq";

  src = pkgs.fetchFromGitHub {
    owner = "TwelveTake-Studios";
    repo = "reaper-mcp";
    rev = "v${versions.version}";
    inherit (versions) hash;
  };

  server = pkgs.writeShellScript "reaper-mcp" ''
    export UV_PYTHON_DOWNLOADS=never
    exec ${pkgs.uv}/bin/uvx --python ${pkgs.python3}/bin/python3 \
      --from twelvetake-reaper-mcp==${versions.version} twelvetake-reaper-mcp "$@"
  '';

  updater = pkgs.writeShellScript "reaper-mcp-update.sh" ''
    set -euo pipefail
    file="$T3OS_REPO/nixos/modules/leisure/reaper/versions.json"
    current=$(${jq} -r .version "$file")
    latest=$(${pkgs.curl}/bin/curl -fsSL https://api.github.com/repos/TwelveTake-Studios/reaper-mcp/releases/latest | ${jq} -r '.tag_name | ltrimstr("v")')
    if [[ "$current" == "$latest" ]]; then
      echo "reaper-mcp: $current (up to date)"
      exit 0
    fi
    hash=$(nix flake prefetch --json "github:TwelveTake-Studios/reaper-mcp/v$latest" | ${jq} -r .hash)
    ${jq} -n --arg v "$latest" --arg h "$hash" '{version: $v, hash: $h}' > "$file"
    echo "reaper-mcp: $current -> $latest"
  '';
in
{
  config = lib.mkIf cfg.enable (
    lib.mkMerge [
      {
        home.packages = [ pkgs.reaper ];

        xdg.mimeApps.defaultApplications = lib.genAttrs [
          "application/x-reaper-project"
          "application/x-reaper-project-backup"
          "application/x-reaper-theme"
          "application/x-reaper-pkg"
        ] (_: "cockos-reaper.desktop");
      }
      (lib.mkIf cfg.mcp.enable {
        t3os.cli.updaters = [
          {
            name = "reaper-mcp";
            script = updater;
          }
        ];

        xdg.configFile = {
          "REAPER/Scripts/reaper_mcp_bridge.lua".source = "${src}/reaper_mcp_bridge.lua";
          "REAPER/Effects/TwelveTake/twelvetake_mcp_analyzer.jsfx".source =
            "${src}/twelvetake_mcp_analyzer.jsfx";
          "REAPER/Scripts/__startup.lua".text = ''
            local ok, err = pcall(dofile, reaper.GetResourcePath() .. "/Scripts/reaper_mcp_bridge.lua")
            if not ok then
              reaper.ShowConsoleMsg("REAPER MCP bridge did not start: " .. tostring(err) .. "\n")
            end
          '';
        };

        home.activation.reaperMcpRegister = lib.mkIf config.t3os.module.ai.claude-code.enable (
          lib.hm.dag.entryAfter [ "linkGeneration" ] ''
            f="$HOME/.claude.json"
            if [ -f "$f" ]; then
              tmp=$(mktemp "$f.XXXXXX")
              ${jq} --arg cmd "${server}" '.mcpServers.reaper = {type: "stdio", command: $cmd, args: [], env: {}}' "$f" > "$tmp" \
                && run mv "$tmp" "$f" || rm -f "$tmp"
            fi
          ''
        );
      })
    ]
  );
}
