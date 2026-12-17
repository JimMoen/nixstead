# mise manages language runtimes (erlang, elixir, rust, go, node, ...).
#
# Nix provides the mise *binary*; the runtimes it installs are imperative and
# land in ~/.local/share/mise/installs. Global tool versions are set below,
# per-project versions belong in each project's mise.toml or .tool-versions.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.mise;
in
{
  options.invesgate.home.mise = {
    enable = lib.mkEnableOption "mise language runtime manager";
  };

  config = lib.mkIf cfg.enable {
    programs.mise = {
      enable = true;
      enableZshIntegration = true;

      globalConfig = {
        # No `settings` are needed: nixpkgs' mise package already disables
        # self-update by shipping lib/mise/.disable-self-update, so the binary
        # cannot try to overwrite itself inside the read-only store.
        tools.node = "lts";
      };
    };
  };
}
