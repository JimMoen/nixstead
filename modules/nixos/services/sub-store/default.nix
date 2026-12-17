# Declarative rootless Podman Sub-Store.
#
# The container publishes only on loopback. Tailnet publication is opt-in and
# uses Tailscale Serve HTTPS, never Tailscale Funnel or a LAN interface. The
# frontend backend path is supplied by a SOPS-rendered environment file; the
# secret stores only a base64url string and this module adds the leading slash.
{
  config,
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  cfg = config.invesgate.system.sub-store;
  podman = config.virtualisation.podman.package;
  home = config.users.users.${primaryUser}.home;
  userGroup = config.users.users.${primaryUser}.group;
  podmanStorageDir = "${home}/.local/share/containers";
  environmentFile = "/run/secrets/rendered/sub-store.env";

  prepareScript = pkgs.writeShellScript "sub-store-prepare" ''
    set -eu
    umask 0077

    attempt=1
    while [ -z "$(${pkgs.iproute2}/bin/ip -4 route show default)" ]; do
      if [ "$attempt" -ge 60 ]; then
        echo "Sub-Store: no IPv4 default route after 60 seconds" >&2
        exit 1
      fi
      attempt=$((attempt + 1))
      ${pkgs.coreutils}/bin/sleep 1
    done

    if ! ${podman}/bin/podman image exists ${lib.escapeShellArg cfg.image}; then
      ${podman}/bin/podman pull ${lib.escapeShellArg cfg.image}
    fi
  '';

  runScript = pkgs.writeShellScript "sub-store-run" ''
    exec ${podman}/bin/podman run \
      --name sub-store \
      --label io.containers.autoupdate=disabled \
      --replace \
      --rm \
      --pull=never \
      --env-file ${lib.escapeShellArg environmentFile} \
      --publish ${lib.escapeShellArg "127.0.0.1:${toString cfg.port}:${toString cfg.containerPort}"} \
      --volume ${lib.escapeShellArg "${cfg.dataDir}:/opt/app/data:rw"} \
      ${lib.escapeShellArg cfg.image}
  '';

  healthScript = pkgs.writeShellScript "sub-store-healthcheck" ''
    set -eu

    url=${lib.escapeShellArg "http://127.0.0.1:${toString cfg.port}/"}
    attempt=1
    while [ "$attempt" -le 60 ]; do
      status=$(${pkgs.curl}/bin/curl \
        --noproxy '*' \
        --silent \
        --show-error \
        --max-time 2 \
        --output /dev/null \
        --write-out '%{http_code}' \
        "$url" || true)
      status=''${status:-000}
      case "$status" in
        2?? | 3?? | 401 | 403) exit 0 ;;
      esac
      attempt=$((attempt + 1))
      ${pkgs.coreutils}/bin/sleep 1
    done

    echo "Sub-Store did not become healthy at $url (last status: $status)" >&2
    exit 1
  '';

  stopScript = pkgs.writeShellScript "sub-store-stop" ''
    ${podman}/bin/podman stop --time 30 sub-store 2>/dev/null || true
    ${podman}/bin/podman rm --force sub-store 2>/dev/null || true
  '';
in
{
  options.invesgate.system.sub-store = {
    enable = lib.mkEnableOption "the rootless Sub-Store container";

    image = lib.mkOption {
      type = lib.types.nonEmptyStr;
      default = "docker.io/xream/sub-store:latest";
      description = ''
        Container image to run. The image is pulled only when it is absent;
        the service does not update it automatically, even with a mutable tag.
      '';
    };

    port = lib.mkOption {
      type = lib.types.port;
      default = 53001;
      description = "Loopback HTTP port exposed by Sub-Store.";
    };

    containerPort = lib.mkOption {
      type = lib.types.port;
      default = 3001;
      description = "HTTP port Sub-Store listens on inside the container.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "${home}/.local/share/sub-store/data";
      description = ''
        Persistent Sub-Store data directory. It is mounted at /opt/app/data
        and must be writable by the primary user.
      '';
    };

    corsAllowedOrigins = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "https://construct.example.ts.net:53001" ];
      description = ''
        Exact browser origins allowed by Sub-Store. Keep this list narrow;
        CORS is not authentication.
      '';
    };

    tailnet = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Publish Sub-Store through Tailscale Serve HTTPS. This is disabled by
          default because publication exposes Sub-Store to devices permitted
          by the tailnet ACL. Keep the backend path secret and restrict the
          ACL before enabling it.
        '';
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.hasPrefix "/" cfg.dataDir;
        message = "invesgate.system.sub-store.dataDir must be an absolute path";
      }
    ];

    users.users.${primaryUser}.linger = true;
    virtualisation.podman.enable = true;

    systemd.services.sub-store-storage = {
      description = "Prepare Sub-Store persistent storage";
      wantedBy = [ "multi-user.target" ];
      before = [ "home-manager-${primaryUser}.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };
      script = ''
        ${pkgs.coreutils}/bin/install -d -m 0700 -o ${primaryUser} -g ${userGroup} \
          ${lib.escapeShellArg cfg.dataDir} ${lib.escapeShellArg podmanStorageDir}
      '';
    };

    systemd.user.services.sub-store = {
      description = "Sub-Store subscription manager";
      wantedBy = [ "default.target" ];

      # A user manager cannot reliably order against the system
      # network-online.target. The preflight waits for a default route and the
      # restart policy retries image acquisition during boot.
      unitConfig = {
        ConditionUser = primaryUser;
        StartLimitIntervalSec = 0;
        StartLimitBurst = 0;
      };

      path = [
        "/run/wrappers"
        podman
        pkgs.coreutils
        pkgs.iproute2
        pkgs.curl
      ];

      serviceConfig = {
        Type = "simple";
        ExecStartPre = prepareScript;
        ExecStart = runScript;
        ExecStartPost = healthScript;
        ExecStop = stopScript;
        Restart = "on-failure";
        RestartSec = 10;
        TimeoutStartSec = "10min";
        TimeoutStopSec = "45s";
        KillMode = "mixed";
      };
    };

    invesgate.system.tailscale-serve = lib.mkIf cfg.tailnet.enable {
      enable = true;
      endpoints.sub-store = {
        port = cfg.port;
        backendPort = cfg.port;
      };
    };
  };
}
