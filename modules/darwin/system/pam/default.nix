# Allows sudo to be authorised with Touch ID.
#
# macOS ships /etc/pam.d/sudo containing `auth include sudo_local`, and
# sudo_local exists precisely so that local configuration survives system
# updates. nix-darwin already manages that file, so this needs no manual edit.
#
# `sufficient` rather than `required`: a failed or unavailable fingerprint
# falls through to the password prompt instead of locking sudo out.
{ config, lib, ... }:
let
  cfg = config.invesgate.system.pam;
in
{
  options.invesgate.system.pam = {
    enable = lib.mkEnableOption "Touch ID for sudo";
  };

  config = lib.mkIf cfg.enable {
    environment.etc."pam.d/sudo_local".text = ''
      # Touch ID for sudo. Falls back to the password prompt.
      auth       sufficient     pam_tid.so
    '';
  };
}
