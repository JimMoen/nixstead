# macOS-only command line tools.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.darwinPackages;
in
{
  options.invesgate.home.darwinPackages = {
    enable = lib.mkEnableOption "macOS command line tools";
  };

  config = lib.mkIf cfg.enable {
    # Keep Docker's mutable config on the XDG path selected by the XDG module.
    xdg.configFile."docker/cli-plugins/docker-compose".source =
      "${pkgs.docker-compose}/bin/docker-compose";

    home.packages = with pkgs; [
      # Mac App Store CLI. nix-darwin provides mas during brew activation, but
      # that copy is not available afterwards.
      mas

      # Container runtime: colima runs a minimal Linux VM with dockerd inside.
      colima
      docker-client
      docker-compose
    ];
  };
}
