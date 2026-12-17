# Tailnet-only SFTPGo WebDAV service.
#
# SFTPGo provides one WebDAV endpoint with per-account home directories and a
# WebAdmin UI for runtime account management. Both listeners stay on loopback
# and are published through Tailscale Serve. The initial administrator
# credential is rendered from SOPS instead of entering the Nix store.
{
  config,
  lib,
  ...
}:
let
  cfg = config.invesgate.system.webdav;
  usersDir = "${cfg.dataDir}/users";
in
{
  options.invesgate.system.webdav = {
    enable = lib.mkEnableOption "the SFTPGo WebDAV service";

    port = lib.mkOption {
      type = lib.types.port;
      default = 53002;
      description = "Loopback HTTP port used by SFTPGo WebDAV.";
    };

    adminPort = lib.mkOption {
      type = lib.types.port;
      default = 53003;
      description = "Loopback HTTP port used by SFTPGo WebAdmin and WebClient.";
    };

    dataDir = lib.mkOption {
      type = lib.types.str;
      default = "/var/lib/sftpgo";
      description = ''
        Directory that stores the SFTPGo database and per-account files.
      '';
    };

    adminUsername = lib.mkOption {
      type = lib.types.str;
      default = "admin";
      description = ''
        Initial WebAdmin administrator name. This is only used when the
        database does not contain an administrator yet.
      '';
    };

    tailnet = {
      enable = lib.mkOption {
        type = lib.types.bool;
        default = false;
        description = ''
          Publish WebDAV through Tailscale Serve HTTPS. Keep this disabled
          until the tailnet ACL permits only the intended clients.
        '';
      };

      httpsPort = lib.mkOption {
        type = lib.types.port;
        default = 53002;
        description = "Tailnet HTTPS port advertised for WebDAV.";
      };

      adminHttpsPort = lib.mkOption {
        type = lib.types.port;
        default = 53003;
        description = "Tailnet HTTPS port advertised for WebAdmin and WebClient.";
      };
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = lib.hasPrefix "/" cfg.dataDir;
        message = "invesgate.system.webdav.dataDir must be an absolute path";
      }
      {
        assertion = builtins.match "[A-Za-z0-9._-]+" cfg.adminUsername != null;
        message = "invesgate.system.webdav.adminUsername contains unsupported characters";
      }
      {
        assertion = cfg.port != cfg.adminPort;
        message = "invesgate.system.webdav.port and adminPort must differ";
      }
      {
        assertion = !cfg.tailnet.enable || config.services.tailscale.enable;
        message = "invesgate.system.webdav.tailnet requires Tailscale";
      }
      {
        assertion = !cfg.tailnet.enable || cfg.tailnet.httpsPort != cfg.tailnet.adminHttpsPort;
        message = "invesgate.system.webdav tailnet HTTPS ports must differ";
      }
      {
        assertion = config.invesgate.system.secrets.enable;
        message = "invesgate.system.webdav requires SOPS-managed secrets";
      }
    ];

    services.sftpgo = {
      enable = true;
      inherit (cfg) dataDir;
      settings = {
        data_provider = {
          create_default_admin = true;
          driver = "sqlite";
          name = "${cfg.dataDir}/sftpgo.db";
          users_base_dir = usersDir;
        };
        httpd.bindings = [
          {
            address = "127.0.0.1";
            port = cfg.adminPort;
            enable_web_admin = true;
            enable_web_client = true;
          }
        ];
        webdavd.bindings = [
          {
            address = "127.0.0.1";
            port = cfg.port;
          }
        ];
      };
    };

    systemd.tmpfiles.rules = [
      "d ${cfg.dataDir} 0700 ${config.services.sftpgo.user} ${config.services.sftpgo.group} -"
      "d ${usersDir} 0700 ${config.services.sftpgo.user} ${config.services.sftpgo.group} -"
    ];

    systemd.services.sftpgo = {
      after = [ "sops-install-secrets.service" ];
      wants = [ "sops-install-secrets.service" ];
      serviceConfig.StateDirectoryMode = "0700";
      serviceConfig.EnvironmentFile = [
        (config.sops.templates."webdav.env".path or "/run/secrets/rendered/webdav.env")
      ];
    };

    invesgate.system.tailscale-serve = lib.mkIf cfg.tailnet.enable {
      enable = true;
      endpoints = {
        webdav = {
          port = cfg.tailnet.httpsPort;
          backendPort = cfg.port;
        };
        webdav-admin = {
          port = cfg.tailnet.adminHttpsPort;
          backendPort = cfg.adminPort;
        };
      };
    };
  };
}
