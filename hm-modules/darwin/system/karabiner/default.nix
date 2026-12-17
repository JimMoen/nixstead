# Karabiner-Elements configuration.
#
# This module differs from every other one in the repository: Karabiner
# rewrites its own config file whenever its GUI is used, and keeps dated copies
# in automatic_backups/. A plain home.file entry would create a read-only
# symlink into the Nix store and break on the first save.
#
# The trick is to link the *directory* rather than the file, using
# mkOutOfStoreSymlink:
#
#   ~/.config/karabiner -> /nix/store/…-hm_karabiner -> ~/.config/nixstead/config/karabiner
#
# Linking a directory survives both write strategies (in-place writes and
# write-to-temp-then-rename), because a rename happens inside the real
# directory and therefore cannot replace the symlink itself.
#
# `~/.config/nixstead` is a user-local view of the checkout, created by
# scripts/switch.sh. Keeping the checkout path in that view means the actual
# repository location is not part of the public configuration.
#
# Karabiner's own backups land in the repository; .gitignore excludes them.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.karabiner;
in
{
  options.invesgate.home.karabiner = {
    enable = lib.mkEnableOption "Karabiner-Elements configuration";

    directory = lib.mkOption {
      type = lib.types.str;
      default = "${config.home.homeDirectory}/.config/nixstead/config/karabiner";
      example = "/home/alice/.config/nixstead/config/karabiner";
      description = "Absolute path to the writable Karabiner configuration directory.";
    };
  };

  config = lib.mkIf cfg.enable {
    home.file.".config/karabiner".source = config.lib.file.mkOutOfStoreSymlink cfg.directory;
  };
}
