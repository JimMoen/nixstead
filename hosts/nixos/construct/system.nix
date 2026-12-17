{
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  magpieWebPort = 9097;

  lidDisplay = pkgs.writeShellScript "construct-lid-display" ''
    state=$(cat /proc/acpi/button/lid/*/state 2>/dev/null || true)

    case "$state" in
      *closed*)
        ${pkgs.util-linux}/bin/setterm --term linux --blank force </dev/tty0 >/dev/tty0 || true
        ;;
      *open*)
        ${pkgs.util-linux}/bin/setterm --term linux --blank poke </dev/tty0 >/dev/tty0 || true
        ;;
    esac
  '';
in
{
  invesgate.system = {
    common.enable = true;
    ssh.enable = true;
    dev.enable = true;
    secureBoot.enable = true;
    secrets = {
      enable = true;
      ageSshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
      sshAuthorizedKeyIds = [
        "deck_public"
        "blackwall_public"
      ];
      gitPrivateKeyFile = "/home/jimmoen/nixstead/secrets/data/git-construct.sops.yaml";
      interhostPrivateKeyFile = ../../../secrets/data/ssh-construct.sops.yaml;
    };
    monitoring.enable = false;
    rex.enable = true;
    sub-store = {
      enable = true;
      corsAllowedOrigins = [
        "https://construct.roadrunner-dory.ts.net:53001"
      ];
      tailnet.enable = true;
    };
    sing-box = {
      enable = true;
      package = pkgs.sing-box;
      webUiPackage = pkgs.metacubexd;
      subscription.enable = true;
      serve.enable = true;
    };
    tailscale-serve.endpoints.magpie = {
      port = magpieWebPort;
      backendPort = magpieWebPort;
    };
    webdav = {
      enable = true;
      adminUsername = "jimmoen";
      tailnet.enable = true;
    };
  };

  networking.firewall = {
    interfaces."eno1".allowedTCPPorts = [
      22
    ];
    interfaces."wlp2s0".allowedTCPPorts = [
      22
    ];
    interfaces."tailscale0".allowedTCPPorts = [
      22
    ];
  };

  services.tailscale.package = pkgs.tailscale;

  services.acpid = {
    enable = true;
    lidEventCommands = "${lidDisplay}";
  };

  services.thermald.enable = true;

  systemd.sleep.settings.Sleep = {
    AllowSuspend = "yes";
    AllowHibernation = "yes";
    AllowHybridSleep = "no";
    AllowSuspendThenHibernate = "no";
  };

  services.upower = {
    enable = true;
    usePercentageForPolicy = true;
    percentageLow = 20;
    percentageCritical = 10;
    percentageAction = 5;
    criticalPowerAction = "Hibernate";
  };

  home-manager.users.jimmoen =
    { ... }:
    {
      invesgate.home.cli.enable = true;
      invesgate.home.git.enable = true;
      invesgate.home.git.keyPath = "/run/secrets/git-private-key";
      invesgate.home.magpie.enable = true;
      invesgate.home.magpie.web = {
        enable = true;
        port = magpieWebPort;
      };
      invesgate.home.mise.enable = true;
      invesgate.home.packages.enable = true;
      invesgate.home.rex = {
        enable = true;
        server.enable = true;
      };
      invesgate.home.ssh.enable = true;
      invesgate.home.ssh.keyPath = "/run/secrets/git-private-key";
      invesgate.home.ssh.privateConfigFile = ../../../secrets/data/ssh-construct.sops.yaml;
      invesgate.home.yazi.enable = true;
      invesgate.home.zsh = {
        enable = true;
        omzTheme = "re5et";
      };

      home.sessionVariables.SCCACHE_CACHE_SIZE = lib.mkForce "20G";
    };
}
