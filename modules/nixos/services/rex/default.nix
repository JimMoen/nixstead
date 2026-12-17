# Rex login server.
#
# The upstream NixOS module runs one root login server and starts a Rex
# server per operating-system account through PAM. This wrapper keeps the
# repository's enable switch and publishes the login server over Tailscale
# Serve by default, so a phone can connect without SSH keys.
{
  config,
  inputs,
  lib,
  ...
}:
let
  cfg = config.invesgate.system.rex;
in
{
  imports = [ inputs.rex.nixosModules.default ];

  options.invesgate.system.rex = {
    enable = lib.mkEnableOption "Rex login server";

    tailscaleServe = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = true;
        description = "Whether to publish the login server over Tailscale Serve.";
      };

      httpsPort = lib.mkOption {
        type = lib.types.port;
        default = 7297;
        description = "Tailnet HTTPS port used by Tailscale Serve.";
      };

      interface = lib.mkOption {
        type = lib.types.str;
        default = "tailscale0";
        description = "Tailnet interface whose firewall receives the HTTPS port.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = !cfg.tailscaleServe.enable || config.services.tailscale.enable;
        message = "invesgate.system.rex.tailscaleServe requires Tailscale";
      }
      {
        assertion = config.invesgate.system.secrets.enable;
        message = "invesgate.system.rex requires SOPS-managed secrets";
      }
    ];

    services.rex.loginServer = {
      enable = true;
      accountsFile = lib.mkIf config.invesgate.system.secrets.enable (
        config.sops.templates."rex-accounts.jsonc".path
      );

      tailscaleServe = {
        enable = cfg.tailscaleServe.enable;
        httpsPort = cfg.tailscaleServe.httpsPort;
      };
    };

    systemd.services.rex-login-server = {
      after = [ "sops-install-secrets.service" ];
      wants = [ "sops-install-secrets.service" ];
    };

    networking.firewall.interfaces.${cfg.tailscaleServe.interface}.allowedTCPPorts =
      lib.optionals cfg.tailscaleServe.enable
        [ cfg.tailscaleServe.httpsPort ];
  };
}
