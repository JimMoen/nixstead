# Minimal single-node k3s for the headless development host.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.k3s;
in
{
  options.invesgate.system.k3s = {
    enable = lib.mkEnableOption "single-node k3s";

    kubeconfigUser = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      description = "User who receives a private copy of the k3s kubeconfig.";
    };

    disable = lib.mkOption {
      type = lib.types.listOf lib.types.str;
      default = [
        "traefik"
        "servicelb"
        "metrics-server"
      ];
      description = "k3s components to disable for the minimal profile.";
    };
  };

  config = lib.mkIf cfg.enable {
    services.k3s = {
      enable = true;
      role = "server";
      extraKubeletConfig.failSwapOn = lib.mkIf config.zramSwap.enable false;
      extraFlags = [
        "--write-kubeconfig-mode=600"
      ]
      ++ map (component: "--disable=${component}") cfg.disable;
    };

    networking.networkmanager.unmanaged = [
      "interface-name:cni0"
      "interface-name:flannel.1"
    ];
    networking.firewall.interfaces.cni0.allowedTCPPorts = [ 6443 ];

    systemd.services.k3s.unitConfig =
      lib.mkIf (builtins.hasAttr "/var/lib/rancher/k3s" config.fileSystems)
        {
          RequiresMountsFor = "/var/lib/rancher/k3s";
          ConditionPathIsMountPoint = "/var/lib/rancher/k3s";
        };

    systemd.services.k3s-kubeconfig = lib.mkIf (cfg.kubeconfigUser != null) {
      description = "Install a private k3s kubeconfig for the primary user";
      wantedBy = [ "multi-user.target" ];
      requires = [ "k3s.service" ];
      after = [ "k3s.service" ];

      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
      };

      script = ''
        install -d -m 0700 ${config.users.users.${cfg.kubeconfigUser}.home}/.kube
        install -m 0600 /etc/rancher/k3s/k3s.yaml \
          ${config.users.users.${cfg.kubeconfigUser}.home}/.kube/config
        chown -R ${cfg.kubeconfigUser}:${config.users.users.${cfg.kubeconfigUser}.group} \
          ${config.users.users.${cfg.kubeconfigUser}.home}/.kube
      '';
    };

    environment.systemPackages = [ pkgs.kubectl ];
  };
}
