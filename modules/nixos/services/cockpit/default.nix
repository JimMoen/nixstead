{ config, lib, ... }:
let
  cfg = config.invesgate.system.cockpit;
  port = config.services.cockpit.port;
in
{
  options.invesgate.system.cockpit.enable =
    lib.mkEnableOption "Cockpit host management over Tailscale Serve";

  config = lib.mkIf cfg.enable {
    services.cockpit = {
      enable = true;
      showBanner = false;
      openFirewall = false;
      settings.WebService.ProtocolHeader = "X-Forwarded-Proto";
    };

    # Clear the upstream wildcard listener before binding the proxy backend.
    systemd.sockets.cockpit.listenStreams = lib.mkForce [
      ""
      "127.0.0.1:${toString port}"
    ];

    invesgate.system.tailscale-serve = {
      enable = true;
      endpoints.cockpit = {
        inherit port;
        backendPort = port;
      };
    };
  };
}
