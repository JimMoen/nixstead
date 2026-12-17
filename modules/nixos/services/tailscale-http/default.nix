{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.tailscale-http;
  tailscale = config.services.tailscale.package;
  endpointName = name: "tailscale-http-${name}";
  endpointService = name: endpoint: {
    name = endpointName name;
    value = {
      description = "Publish ${name} over tailnet-only HTTP";
      after = [
        "tailscaled.service"
        "network-online.target"
      ];
      wants = [
        "tailscaled.service"
        "network-online.target"
      ];
      requires = [ "tailscaled.service" ];
      wantedBy = [ "multi-user.target" ];

      serviceConfig = {
        # The local tailscaled control socket requires administrative access.
        # The listener itself uses an unprivileged port.
        NoNewPrivileges = true;
        PrivateDevices = true;
        PrivateTmp = true;
        ProtectHome = true;
        ProtectSystem = "strict";
        Restart = "on-failure";
        RestartSec = "5s";
        ExecStart = pkgs.writeShellScript "tailscale-http-${name}" ''
          set -eu
          address=$(${tailscale}/bin/tailscale ip -4)
          exec ${pkgs.socat}/bin/socat \
            TCP-LISTEN:${toString endpoint.port},bind="$address",fork,reuseaddr \
            TCP:127.0.0.1:${toString endpoint.backendPort}
        '';
      };
    };
  };
in
{
  options.invesgate.system.tailscale-http = {
    enable = lib.mkEnableOption "tailnet-only HTTP publication";

    endpoints = lib.mkOption {
      type = lib.types.attrsOf (
        lib.types.submodule {
          options = {
            port = lib.mkOption {
              type = lib.types.port;
              description = "Tailnet HTTP listener port.";
            };
            backendPort = lib.mkOption {
              type = lib.types.port;
              description = "Loopback backend port.";
            };
          };
        }
      );
      default = { };
      description = "Named private HTTP endpoints forwarded to loopback.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.tailscale.enable;
        message = "invesgate.system.tailscale-http requires Tailscale";
      }
      {
        assertion = cfg.endpoints != { };
        message = "invesgate.system.tailscale-http requires at least one endpoint";
      }
    ];

    systemd.services = lib.mapAttrs' endpointService cfg.endpoints;
    networking.firewall.interfaces."tailscale0".allowedTCPPorts = lib.mapAttrsToList (
      _: endpoint: endpoint.port
    ) cfg.endpoints;
  };
}
