# Lightweight host monitoring with Beszel.
#
# The hub listens on localhost by default. The agent connects over loopback and
# uses a key and universal token supplied at runtime; neither secret is stored
# in the Nix store.
{
  config,
  lib,
  options,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.monitoring;
  hubApiHost =
    if cfg.hub.host == "0.0.0.0" || cfg.hub.host == "::" then "127.0.0.1" else cfg.hub.host;
in
{
  options.invesgate.system.monitoring = {
    enable = lib.mkEnableOption "Beszel host monitoring";

    hub = {
      host = lib.mkOption {
        type = lib.types.str;
        default = "127.0.0.1";
        description = "Address the Beszel hub listens on.";
      };

      port = lib.mkOption {
        type = lib.types.port;
        default = 8090;
        description = "Port the Beszel hub listens on.";
      };
    };

    agent = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to run a Beszel agent on this host.";
      };

      smartmon = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = "Whether to enable SMART disk monitoring.";
      };

      environmentFile = lib.mkOption {
        type = lib.types.nullOr lib.types.path;
        default = null;
        description = "Optional environment file containing the agent token.";
      };
    };

    bootstrap = lib.mkOption {
      type = lib.types.bool;
      default = false;
      description = ''
        Create a local Beszel administrator and pair the local agent on first
        boot. This is intended for an initial or disposable setup; managed
        hosts should supply a pre-issued agent token instead.
      '';
    };
  };

  config = lib.mkIf cfg.enable {
    services.beszel.hub = {
      enable = true;
      inherit (cfg.hub) host port;
      dataDir = "/var/lib/beszel-hub";
    };

    services.beszel.agent = lib.mkIf cfg.agent.enable (
      {
        enable = true;
        smartmon.enable = cfg.agent.smartmon;
        environmentFile = cfg.agent.environmentFile;

        environment = {
          HUB_URL = "http://127.0.0.1:${toString cfg.hub.port}";
          KEY_FILE = "/var/lib/beszel-agent/id_ed25519.pub";
          TOKEN_FILE = "/var/lib/beszel-agent/token";
        };
      }
      //
        lib.optionalAttrs ((options.services.beszel ? agent) && (options.services.beszel.agent ? dataDir))
          {
            dataDir = "/var/lib/beszel-agent";
          }
    );

    systemd.services.beszel-bootstrap = lib.mkIf (cfg.bootstrap && cfg.agent.enable) {
      description = "Bootstrap the local Beszel administrator and agent";
      wantedBy = [ "multi-user.target" ];
      requires = [ "beszel-hub.service" ];
      after = [ "beszel-hub.service" ];
      before = [ "beszel-agent.service" ];

      path = with pkgs; [
        coreutils
        curl
        jq
        openssl
      ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        StateDirectory = "beszel-bootstrap";
        UMask = "0077";
      };

      script = ''
        set -eu

        state=/var/lib/beszel-bootstrap
        password_file="$state/admin-password"
        email="admin@example.com"
        hub="http://${hubApiHost}:${toString cfg.hub.port}"

        if [ ! -s "$password_file" ]; then
          openssl rand -hex 24 > "$password_file"
        fi
        password=$(cat "$password_file")

        for _ in $(seq 1 60); do
          if curl -fsS "$hub/api/health" >/dev/null; then
            break
          fi
          sleep 1
        done
        curl -fsS "$hub/api/health" >/dev/null

        credentials=$(jq -nc \
          --arg email "$email" \
          --arg password "$password" \
          '{email: $email, password: $password}')
        auth_payload=$(jq -nc \
          --arg identity "$email" \
          --arg password "$password" \
          '{identity: $identity, password: $password}')

        if ! auth=$(curl -sS --fail-with-body --json "$auth_payload" \
          "$hub/api/collections/users/auth-with-password"); then
          curl -fsS --json "$credentials" "$hub/api/beszel/create-user" >/dev/null
          auth=$(curl -fsS --json "$auth_payload" \
            "$hub/api/collections/users/auth-with-password")
        fi

        token=$(printf '%s' "$auth" | jq -r '.token')
        key=$(curl -fsS -H "Authorization: $token" \
          "$hub/api/beszel/getkey" | jq -r '.key')

        # The universal-token endpoint is GET-only; creation is controlled by
        # query parameters.
        universal=$(curl -fsS -H "Authorization: $token" \
          "$hub/api/beszel/universal-token?enable=1&permanent=1")
        agent_token=$(printf '%s' "$universal" | jq -r '.token')

        install -d -m 0750 -o root -g beszel-agent /var/lib/beszel-agent
        printf '%s\n' "$key" > /var/lib/beszel-agent/id_ed25519.pub
        printf '%s\n' "$agent_token" > /var/lib/beszel-agent/token
        chown root:beszel-agent \
          /var/lib/beszel-agent/id_ed25519.pub \
          /var/lib/beszel-agent/token
        chmod 0644 /var/lib/beszel-agent/id_ed25519.pub
        chmod 0640 /var/lib/beszel-agent/token
      '';
    };

    systemd.services.beszel-agent = lib.mkIf (cfg.bootstrap && cfg.agent.enable) {
      after = [ "beszel-bootstrap.service" ];
      wants = [ "beszel-bootstrap.service" ];
    };
  };
}
