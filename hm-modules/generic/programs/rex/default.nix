# Rex terminal multiplexer.
#
# The upstream flake packages the released Rex binary and provides the
# Home Manager module. Its personal server only runs on Linux; on macOS the
# Rex app runs the server and this module installs the CLI integration.
{
  config,
  inputs,
  lib,
  ...
}:
let
  cfg = config.invesgate.home.rex;
in
{
  imports = [ inputs.rex.homeManagerModules.default ];

  options.invesgate.home.rex = {
    enable = lib.mkEnableOption "Rex terminal multiplexer";

    server.enable = lib.mkEnableOption "personal Rex server";
  };

  config = lib.mkIf cfg.enable {
    programs.rex.enable = true;

    # Rex's ssh guard is only installed when Home Manager owns ~/.ssh/config.
    programs.ssh.enable = lib.mkDefault true;
    programs.ssh.enableDefaultConfig = false;

    services.rex.enable = cfg.server.enable;
  };
}
