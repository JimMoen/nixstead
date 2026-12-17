# SOPS integration shared by Darwin and NixOS.
{
  config,
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  cfg = config.invesgate.system.secrets;
  secretsDir = ../../../../secrets;
  sshIdentities = [
    "deck_public"
    "construct_public"
    "blackwall_public"
  ];
  isDarwin = pkgs.stdenvNoCC.hostPlatform.isDarwin;
  secretOwner = primaryUser;
  secretGroup = if isDarwin then "staff" else "users";
  homeModules = config.home-manager.users.${primaryUser}.invesgate.home;
  gitEnabled = homeModules.git.enable or false;
  sshEnabled = homeModules.ssh.enable or false;
  sshServerEnabled = config.services.openssh.enable or false;
  sshPrivateConfigFile = homeModules.ssh.privateConfigFile or null;
  sshPrivateConfigEnabled = sshEnabled && sshPrivateConfigFile != null;
  subStore = config.invesgate.system.sub-store or { };
  subStoreEnabled = subStore.enable or false;
  subStoreCorsOrigins = subStore.corsAllowedOrigins or [ ];
  subStoreBackendPort = subStore.containerPort or 3001;
  gitPrivateKeyEnabled = cfg.gitPrivateKeyFile != null;
  gitPublicKeyEnabled = cfg.gitPublicKeyFile != null;
  magpie = homeModules.magpie or { };
  magpieWebEnabled = (magpie.web or { }).enable or false;
  webdav = config.invesgate.system.webdav or { };
  webdavEnabled = webdav.enable or false;
  webdavAdminUsername = webdav.adminUsername or "admin";
  rex = (config.services.rex or { }).loginServer or { };
  rexEnabled = rex.enable or false;

  secret = file: key: {
    sopsFile = file;
    inherit key;
    format = "yaml";
    owner = secretOwner;
    group = secretGroup;
    mode = "0400";
  };

  secretTemplate = content: {
    owner = secretOwner;
    group = secretGroup;
    mode = "0400";
    inherit content;
  };

  sshIdentitySecrets = lib.genAttrs sshIdentities (id: secret "${secretsDir}/data/ssh.sops.yaml" id);

  sshIdentityTemplates = lib.listToAttrs (
    map (
      id: lib.nameValuePair "${id}.pub" (secretTemplate config.sops.placeholder."${id}")
    ) sshIdentities
  );
  authorizedKeySecrets = lib.listToAttrs (
    map (
      id:
      lib.nameValuePair "${id}_authorized_key" (
        # sshd reads AuthorizedKeysFile after dropping to the target user.
        (secret "${secretsDir}/data/ssh.sops.yaml" id)
        // {
          owner = secretOwner;
          group = secretGroup;
        }
      )
    ) cfg.sshAuthorizedKeyIds
  );
in
{
  options.invesgate.system.secrets = {
    enable = lib.mkEnableOption "SOPS-managed system secrets";

    ageKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/home/alice/.config/sops/age/keys.txt";
      description = "Path to an unencrypted age identity used during activation.";
    };

    ageSshKeyPaths = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      example = [ "/etc/ssh/ssh_host_ed25519_key" ];
      description = "SSH private keys that sops-nix should convert to age identities.";
    };

    sshAuthorizedKeyIds = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [ ];
      description = "SOPS keys of SSH public identities allowed to log in.";
    };

    gitPrivateKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/etc/nixstead/secrets/data/git-construct.sops.yaml";
      description = "Optional host-specific SOPS document containing this host's Git SSH private key.";
    };

    gitPublicKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/etc/nixstead/secrets/data/git-deck.sops.yaml";
      description = "Optional host-specific SOPS document containing this host's Git SSH public key for agent-backed signing.";
    };

    interhostPrivateKeyFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      description = "SOPS document containing this host's private interhost SSH key.";
    };
  };

  config = lib.mkIf cfg.enable {
    # The per-host key files are referenced by absolute runtime paths so they
    # can be updated without rebuilding. Pure evaluation cannot read those
    # paths, so sops-nix cannot validate them at build time.
    sops.validateSopsFiles = lib.mkIf (gitPrivateKeyEnabled || gitPublicKeyEnabled) (lib.mkForce false);

    # This repository uses age exclusively. Avoid probing unmanaged RSA host keys.
    sops.gnupg.sshKeyPaths = lib.mkForce [ ];

    sops.age.keyFile = lib.mkIf (cfg.ageKeyFile != null) cfg.ageKeyFile;
    sops.age.sshKeyPaths = lib.mkIf (cfg.ageSshKeyPaths != [ ]) cfg.ageSshKeyPaths;

    sops.secrets = lib.mkMerge [
      (lib.mkIf gitEnabled {
        git-name = secret "${secretsDir}/data/git.sops.yaml" "git_name";
        git-email = secret "${secretsDir}/data/git.sops.yaml" "git_email";
        git-allowed-signer = secret "${secretsDir}/data/git.sops.yaml" "git_allowed_signer";
      })
      (lib.mkIf sshPrivateConfigEnabled {
        ssh-private-config = secret sshPrivateConfigFile "ssh_private_config";
      })
      (lib.mkIf (sshEnabled || sshServerEnabled) sshIdentitySecrets)
      (lib.mkIf (cfg.sshAuthorizedKeyIds != [ ]) authorizedKeySecrets)
      (lib.mkIf subStoreEnabled {
        sub-store-backend-path = secret "${secretsDir}/data/sub-store.sops.yaml" "backend_path";
      })
      (lib.mkIf magpieWebEnabled {
        magpie-web-key = secret "${secretsDir}/data/magpie.sops.yaml" "web_key";
      })
      (lib.mkIf webdavEnabled {
        webdav-admin-password = secret "${secretsDir}/data/webdav.sops.yaml" "password";
      })
      (lib.mkIf rexEnabled {
        rex-tailscale-principal = secret "${secretsDir}/data/tailscale.sops.yaml" "tailscale_principal";
      })
      (lib.mkIf gitPrivateKeyEnabled {
        git-private-key = (secret cfg.gitPrivateKeyFile "git_private_key") // {
          path = "/run/secrets/git-private-key";
        };
      })
      (lib.mkIf gitPublicKeyEnabled {
        git-public-key = (secret cfg.gitPublicKeyFile "git_public_key") // {
          path = "/run/secrets/git-public-key";
        };
      })
      (lib.mkIf (cfg.interhostPrivateKeyFile != null) {
        "${config.networking.hostName}-interhost-private-key" =
          (secret cfg.interhostPrivateKeyFile "private_key")
          // {
            path = "/run/secrets/ssh-${config.networking.hostName}";
          };
      })
    ];

    sops.templates = lib.mkMerge [
      (lib.mkIf gitEnabled {
        "git-private.inc" = secretTemplate ''
          [user]
            name = ${config.sops.placeholder.git-name}
            email = ${config.sops.placeholder.git-email}
        '';
        "allowed_signers" = secretTemplate config.sops.placeholder.git-allowed-signer;
      })
      (lib.mkIf sshPrivateConfigEnabled {
        "ssh-private.conf" = secretTemplate config.sops.placeholder.ssh-private-config;
      })
      (lib.mkIf (sshEnabled || sshServerEnabled) sshIdentityTemplates)
      (lib.mkIf subStoreEnabled {
        "sub-store.env" = secretTemplate (
          lib.concatStringsSep "\n" (
            [
              "SUB_STORE_FRONTEND_BACKEND_PATH=/${config.sops.placeholder."sub-store-backend-path"}"
              "SUB_STORE_BACKEND_MERGE=true"
              "SUB_STORE_BACKEND_PREFIX=true"
              "SUB_STORE_BACKEND_API_PORT=${toString subStoreBackendPort}"
            ]
            ++ lib.optional (subStoreCorsOrigins != [ ]) (
              "SUB_STORE_CORS_ALLOWED_ORIGINS=${lib.concatStringsSep "," subStoreCorsOrigins}"
            )
          )
          + "\n"
        );
      })
      (lib.mkIf webdavEnabled {
        "webdav.env" =
          (secretTemplate ''
            SFTPGO_DEFAULT_ADMIN_USERNAME=${webdavAdminUsername}
            SFTPGO_DEFAULT_ADMIN_PASSWORD=${config.sops.placeholder."webdav-admin-password"}
          '')
          // {
            owner = config.services.sftpgo.user;
            group = config.services.sftpgo.group;
          };
      })
      (lib.mkIf rexEnabled {
        "rex-accounts.jsonc" =
          (secretTemplate ''
            {
              "version": 1,
              "accounts": {
                "${primaryUser}": {
                  "principals": [
                    "${config.sops.placeholder."rex-tailscale-principal"}"
                  ]
                }
              },
              "defaults": {
                "${config.sops.placeholder."rex-tailscale-principal"}": "${primaryUser}"
              }
            }
          '')
          // {
            owner = "root";
            group = "root";
            reloadUnits = [ "rex-login-server.service" ];
          };
      })
    ];

    services.openssh.authorizedKeysFiles = lib.mkIf (!isDarwin) (
      lib.mkBefore (map (id: config.sops.secrets."${id}_authorized_key".path) cfg.sshAuthorizedKeyIds)
    );
  };
}
