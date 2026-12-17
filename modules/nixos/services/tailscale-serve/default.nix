# Private HTTPS publication through Tailscale Serve.
#
# Each endpoint gets its own oneshot unit. Tailscale Serve stores the mapping
# in tailscaled, so the unit is idempotent and its ExecStop removes only the
# port it owns. This is deliberately separate from tailscale-http: Serve
# terminates TLS with a Tailscale-managed certificate and is not reachable from
# the LAN.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.tailscale-serve;
  tailscale = config.services.tailscale.package;
  endpointName = name: "tailscale-serve-${name}";

  endpointService = name: endpoint: {
    name = endpointName name;
    value = {
      description = "Tailscale Serve HTTPS endpoint ${name}";
      after = [
        "rex-tailscale-serve.service"
        "tailscaled.service"
        "network-online.target"
      ];
      wants = [
        "tailscaled.service"
        "network-online.target"
      ];
      requires = [ "tailscaled.service" ];
      wantedBy = [ "multi-user.target" ];

      unitConfig = {
        StartLimitIntervalSec = 0;
        StartLimitBurst = 0;
      };

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        TimeoutStartSec = "90s";
        TimeoutStopSec = "30s";
        Restart = "on-failure";
        RestartSec = "1min";
        ExecStart = pkgs.writeShellScript "tailscale-serve-${name}" ''
          set -eu

          lock=/run/tailscale-serve.lock
          attempt=1
          while [ "$attempt" -le 6 ]; do
            if ${pkgs.util-linux}/bin/flock --timeout 10 "$lock" \
              ${pkgs.coreutils}/bin/timeout --kill-after=5s 10s \
                ${tailscale}/bin/tailscale serve --bg --yes \
                  --https=${toString endpoint.port} \
                  http://127.0.0.1:${toString endpoint.backendPort}; then
              exit 0
            fi
            attempt=$((attempt + 1))
            ${pkgs.coreutils}/bin/sleep 2
          done

          exit 1
        '';
        ExecStop = pkgs.writeShellScript "tailscale-serve-${name}-stop" ''
          ${tailscale}/bin/tailscale serve \
            --https=${toString endpoint.port} off || true
        '';
      };
    };
  };
in
{
  options.invesgate.system.tailscale-serve = {
    enable = lib.mkEnableOption "Tailscale Serve HTTPS endpoints";

    interface = lib.mkOption {
      type = lib.types.str;
      default = "tailscale0";
      description = "Tailnet interface whose firewall receives the HTTPS ports.";
    };

    endpoints = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            port = lib.mkOption {
              type = lib.types.port;
              description = "HTTPS port advertised by Tailscale Serve.";
            };
            backendPort = lib.mkOption {
              type = lib.types.port;
              description = "Loopback HTTP backend port.";
            };
          };
        }
      );
      default = { };
      description = "Named HTTPS endpoints served privately to the tailnet.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.tailscale.enable;
        message = "invesgate.system.tailscale-serve requires Tailscale";
      }
      {
        assertion = cfg.endpoints != { };
        message = "invesgate.system.tailscale-serve requires at least one endpoint";
      }
    ];

    systemd.services = lib.mapAttrs' endpointService cfg.endpoints;

    networking.firewall.interfaces.${cfg.interface}.allowedTCPPorts = lib.mapAttrsToList (
      _: endpoint: endpoint.port
    ) cfg.endpoints;
  };
}
