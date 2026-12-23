{
  config,
  inputs,
  lib,
  pkgs,
  primaryUser,
  ...
}:
let
  home = config.users.users.${primaryUser}.home;
  nixstead = "${home}/.config/nixstead";
  magpieWebPort = 9097;
  sopsPackage =
    (inputs.sops-nix.packages.${pkgs.stdenv.hostPlatform.system}.sops-install-secrets).overrideAttrs
      (old: {
        goModules = old.goModules.overrideAttrs (modules: {
          preBuild = ''
            export GOPROXY=https://goproxy.cn,direct
            export GOSUMDB=off
          ''
          + (modules.preBuild or "");
        });
      });
in
{
  invesgate.system = {
    common.enable = true;
    libvirt.enable = true;
    cockpit.enable = true;
    k3s.enable = true;
    headlamp.enable = true;
    ssh.enable = true;
    dev = {
      enable = true;
      full = true;
    };
    secrets = {
      enable = true;
      ageSshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];
      sshAuthorizedKeyIds = [
        "deck_public"
        "construct_public"
      ];
      gitPrivateKeyFile = "${nixstead}/secrets/data/git-blackwall.sops.yaml";
      interhostPrivateKeyFile = ../../../secrets/data/ssh-blackwall.sops.yaml;
    };
    rex.enable = true;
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
    monitoring = {
      enable = true;
      bootstrap = true;
      agent.smartmon = true;
    };
  };

  # The upstream sops package fetches Go modules from proxy.golang.org during
  # the fixed-output vendor step. Blackwall cannot reach that host, so use a
  # reachable Go proxy for that build only.
  sops.package = sopsPackage;

  networking.firewall = {
    # First-install recovery path: the LAN SSH port is open before the final
    # interface names and tailnet policy are verified. Narrow this to the LAN
    # and tailscale0 after the first boot.
    allowedTCPPorts = [ 22 ];
  };

  services.cockpit.allowed-origins = [
    "https://blackwall.roadrunner-dory.ts.net:${toString config.services.cockpit.port}"
  ];

  services.tailscale.package = pkgs.tailscale;
  services.fwupd.enable = true;

  home-manager.users.${primaryUser} =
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
      invesgate.home.ssh.privateConfigFile = ../../../secrets/data/ssh-blackwall.sops.yaml;
      invesgate.home.xdg.enable = true;
      invesgate.home.yazi.enable = true;
      invesgate.home.zsh = {
        enable = true;
        omzTheme = "tjkirch";
      };
    };
}
