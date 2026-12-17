# Filee desktop file converter.
#
# Filee has no nixpkgs package or Homebrew cask. Its macOS preview release is
# an ad-hoc signed, non-notarized tar.gz, so pin the arm64 artifact here and
# let Home Manager copy the app into the per-user Applications directory.
# Settings and downloaded conversion engines stay in the user's profile.
{
  config,
  lib,
  outputs,
  system,
  ...
}:
{
  options.invesgate.home.filee = {
    enable = lib.mkEnableOption "Filee file converter";
  };

  config = lib.mkIf config.invesgate.home.filee.enable {
    home.packages = [ outputs.packages.${system}.filee ];
  };
}
