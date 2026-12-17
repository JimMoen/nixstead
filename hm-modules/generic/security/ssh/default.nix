# Cross-platform SSH client configuration. Host-specific aliases and keys are
# rendered from a SOPS document that only the local host can decrypt.
{
  config,
  lib,
  ...
}:
let
  cfg = config.invesgate.home.ssh;

  rexIncludes = lib.optionals config.programs.rex.enable [
    "Include ~/.config/rex/ssh_config"
    "Include ${config.programs.rex.package}/share/rex/ssh_config.d/50-rex.conf"
  ];

  sharedIncludes = [
    "Include ~/.ssh/config.d/temporary/*.conf"
    "Include ~/.ssh/config.d/public/*.conf"
  ]
  ++ lib.optional (cfg.privateConfigFile != null) "Include /run/secrets/rendered/ssh-private.conf";
in
{
  options.invesgate.home.ssh = {
    enable = lib.mkEnableOption "SSH client configuration";

    proxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "127.0.0.1:7890";
      description = "SOCKS5 proxy used for GitHub over SSH.";
    };

    keyPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/git-public-key";
      description = "Optional runtime path to this host's SSH key material used for GitHub.";
    };

    privateConfigFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "SOPS document containing this host's private SSH client configuration.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.ssh = {
      enable = true;
      enableDefaultConfig = false;

      # Home Manager joins `programs.ssh.includes` with spaces, producing one
      # long Include line. Point it at one generated file instead, so each
      # Include directive stays on its own line.
      includes = lib.mkForce [ "~/.ssh/config.d/includes.conf" ];

      settings = {
        "*" = {
          IdentitiesOnly = "yes";
        };

        "github.com" = {
          Hostname = "ssh.github.com";
          Port = 443;
          User = "git";
        }
        // lib.optionalAttrs (cfg.keyPath != null) {
          IdentityFile = cfg.keyPath;
        };
      };
    };

    home.file.".ssh/config.d/includes.conf".text = lib.concatLines (rexIncludes ++ sharedIncludes);

    home.file.".ssh/config.d/temporary/.keep".text = "";
    home.file.".ssh/config.d/public/.keep".text = "";
  };
}
