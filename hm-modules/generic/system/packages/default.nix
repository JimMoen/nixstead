# General-purpose command line tools.
#
# Language runtimes deliberately do not live here; mise owns them.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.packages;
in
{
  options.invesgate.home.packages = {
    enable = lib.mkEnableOption "command line tools";
  };

  config = lib.mkIf cfg.enable {
    home.packages =
      (with pkgs; [
        # Search: ripgrep matches file *contents*, fd matches file *names*.
        ripgrep
        fd

        # Syntax-highlighted `cat` replacement.
        bat

        # ls replacement used by the `ls` aliases in the zsh module.
        lsd

        # Process viewer.
        htop

        # System overview, resource and disk usage.
        btop
        duf

        # Log viewer and tldr command examples.
        lnav
        tealdeer

        # GitHub CLI: git's credential helper and `gh auth` both rely on it.
        gh

        # Commit-message linting for the repository's commit-msg hook.
        gitlint

        # SOPS tooling and pre-commit secret scanning.
        age
        gitleaks
        sops
        ssh-to-age
      ])
      ++ [ pkgs.fastfetch ];
  };
}
