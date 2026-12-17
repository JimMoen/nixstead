# magpie's terminal build for the headless host.
#
# The upstream flake also exposes the GTK desktop build, but the NixOS hosts have
# no graphical session. Install the CLI/TUI build instead.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.magpie;

  webScript = pkgs.writeShellScript "magpie-web" ''
    set -eu

    key_file="${cfg.web.keyFile}"
    attempt=1
    while [ ! -r "$key_file" ]; do
      if [ "$attempt" -ge 60 ]; then
        echo "magpie-web: secret file is not readable: $key_file" >&2
        exit 1
      fi
      attempt=$((attempt + 1))
      ${pkgs.coreutils}/bin/sleep 1
    done

    key="$(${pkgs.coreutils}/bin/tr -d '\r\n' < "$key_file")"
    case "$key" in
      "" | *[!A-Za-z0-9._~-]*)
        echo "magpie-web: invalid MAGPIE_WEB_KEY in $key_file" >&2
        exit 1
        ;;
    esac
    if [ "''${#key}" -lt 16 ]; then
      echo "magpie-web: MAGPIE_WEB_KEY must be at least 16 characters" >&2
      exit 1
    fi
    export MAGPIE_WEB_KEY="$key"
    unset key

    fqdn="$(${pkgs.coreutils}/bin/timeout 5s \
      ${pkgs.tailscale}/bin/tailscale status --json 2>/dev/null \
      | ${pkgs.jq}/bin/jq -r '.Self.DNSName // empty' 2>/dev/null || true)"
    fqdn="''${fqdn%.}"
    if [ -n "$fqdn" ]; then
      export MAGPIE_WEB_URL="https://$fqdn:${toString cfg.web.port}"
    fi

    exec ${pkgs.magpie-cli}/bin/magpie web \
      --addr "127.0.0.1:${toString cfg.web.port}" \
      --no-open \
      ${lib.optionalString cfg.web.gateway "--gateway"}
  '';
in
{
  options.invesgate.home.magpie = {
    enable = lib.mkEnableOption "magpie model gateway (terminal build)";

    web = {
      enable = lib.mkEnableOption "the Magpie WebUI as a user service";

      port = lib.mkOption {
        type = lib.types.port;
        default = 9097;
        description = "Loopback port for the Magpie WebUI.";
      };

      gateway = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Run the WebUI in gateway-only mode, hiding Agents, Sessions and
          Library. The default keeps the full WebUI available.
        '';
      };

      keyFile = lib.mkOption {
        type = lib.types.str;
        default = "/run/secrets/magpie-web-key";
        description = ''
          Runtime file containing the stable MAGPIE_WEB_KEY. The file must be
          readable by the primary user and must not be stored in the Nix store.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    home.packages = [ pkgs.magpie-cli ];

    systemd.user.services.magpie-web = lib.mkIf cfg.web.enable {
      Unit = {
        Description = "Magpie WebUI";
        After = [ "network-online.target" ];
        Wants = [ "network-online.target" ];
      };

      Service = {
        ExecStart = webScript;
        Restart = "on-failure";
        RestartSec = 5;
        TimeoutStopSec = 15;
      };

      Install.WantedBy = [ "default.target" ];
    };
  };
}
