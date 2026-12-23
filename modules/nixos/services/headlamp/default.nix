{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.headlamp;
  port = 4466;
  # The browser supplies the user's token. Never give the server the admin kubeconfig.
  kubeconfig = pkgs.writeText "headlamp-kubeconfig" ''
    apiVersion: v1
    kind: Config
    clusters:
      - name: local
        cluster:
          server: https://127.0.0.1:6443
          certificate-authority: /run/credentials/headlamp.service/ca.crt
    contexts:
      - name: local
        context:
          cluster: local
          user: viewer
    current-context: local
    users:
      - name: viewer
        user: {}
  '';
in
{
  options.invesgate.system.headlamp.enable =
    lib.mkEnableOption "Headlamp for the local K3s server over Tailscale Serve";

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = config.services.k3s.enable && config.services.k3s.role == "server";
        message = "Headlamp requires a local K3s server.";
      }
    ];

    systemd.services.headlamp = {
      description = "Headlamp Kubernetes dashboard";
      wantedBy = [ "k3s.service" ];
      after = [ "k3s.service" ];
      bindsTo = [ "k3s.service" ];
      partOf = [ "k3s.service" ];
      environment.HOME = "/run/headlamp";
      serviceConfig = {
        DynamicUser = true;
        RuntimeDirectory = "headlamp";
        LoadCredential = "ca.crt:/var/lib/rancher/k3s/server/tls/server-ca.crt";
        # Headlamp also reads the dynamic cluster list when only a static context is configured.
        ExecStartPre =
          let
            empty = pkgs.writeText "empty-kubeconfig" "contexts: []";
          in
          "${pkgs.coreutils}/bin/install -Dm600 ${empty} %t/headlamp/.config/Headlamp/kubeconfigs/config";
        ExecStart = lib.concatStringsSep " " [
          "${pkgs.headlamp-server}/bin/headlamp-server"
          "-html-static-dir ${pkgs.headlamp-frontend}"
          "-kubeconfig ${kubeconfig}"
          "-listen-addr 127.0.0.1"
          "-port ${toString port}"
        ];
        Restart = "on-failure";
        RestartSec = "5s";
        ProtectHome = true;
        PrivateTmp = true;
      };
    };

    invesgate.system.tailscale-serve = {
      enable = true;
      endpoints.headlamp = {
        inherit port;
        backendPort = port;
      };
    };
  };
}
