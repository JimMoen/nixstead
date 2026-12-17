# System fonts.
#
# macOS applications resolve fonts through CoreText, which does not read the
# Nix store directly. nix-darwin links these packages into
# `/Library/Fonts/Nix Fonts` during activation.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.system.fonts;
in
{
  options.invesgate.system.fonts = {
    enable = lib.mkEnableOption "fonts installed into /Library/Fonts/Nix Fonts";
  };

  config = lib.mkIf cfg.enable {
    fonts.packages = [ pkgs.nerd-fonts.symbols-only ];
  };
}
