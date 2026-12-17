# Cross-platform Git configuration. Identity and signing material come from
# SOPS-rendered runtime files, not from the Nix store.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.git;
  useSigning = cfg.keyPath != null;
in
{
  options.invesgate.home.git = {
    enable = lib.mkEnableOption "Git";

    httpProxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "socks5h://127.0.0.1:7890";
      description = "Proxy for HTTPS remotes.";
    };

    keyPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/git-public-key";
      description = "Optional runtime path to this host's SSH key material used for Git signing.";
    };
  };

  config = lib.mkIf cfg.enable {
    # GitHub signs merge commits with its web-flow PGP key. Import it so
    # `%G?` in the Git log format can verify those commits.
    programs.gpg = {
      enable = true;
      publicKeys = [
        {
          source = pkgs.fetchurl {
            url = "https://github.com/web-flow.gpg";
            hash = "sha256-bor2h/YM8/QDFRyPsbJuleb55CTKYMyPN4e9RGaj74Q=";
          };
          trust = "ultimate";
        }
      ];
    };

    programs.git = {
      enable = true;

      signing = lib.mkIf useSigning {
        format = "ssh";
        signByDefault = true;
      };

      includes = lib.optionals useSigning [
        { path = "/run/secrets/rendered/git-private.inc"; }
      ];

      settings = {
        init.defaultBranch = "main";
        gpg.ssh.allowedSignersFile = lib.mkIf useSigning "/run/secrets/rendered/allowed_signers";
        user.signingKey = lib.mkIf useSigning cfg.keyPath;

        url."git@github.com:".insteadOf = "ssh://git@github.com/";
        url."git@gitlab.com:".insteadOf = "ssh://git@gitlab.com/";
        # Clear the inherited osxkeychain helper for GitHub HTTPS only.
        # GitHub SSH remotes and GitLab HTTPS credentials are unaffected.
        credential."https://github.com".helper = [
          ""
          "!${lib.getExe pkgs.gh} auth git-credential"
        ];

        core.pager = lib.getExe pkgs.delta;
        core.excludesfile = "~/.config/git/gitignore";
        delta.side-by-side = true;
        format.pretty =
          "%C(auto)%h "
          + lib.optionalString useSigning "%G? "
          + "%C(blue)%ad%C(reset) %C(green)%an%C(reset)%C(auto)%d%C(reset) %s";
        log.date = "short";
        merge.conflictStyle = "zdiff3";
        diff.colorMoved = "default";
        status.showUntrackedFiles = "all";
      }
      // lib.optionalAttrs (cfg.httpProxy != null) {
        http.proxy = cfg.httpProxy;
        https.proxy = cfg.httpProxy;
      };
    };

    home.file.".config/git/gitignore".text = ''
      # macOS
      .DS_Store
      .AppleDouble
      .LSOverride
      ._*

      # Editors
      *~
      \#*\#
      .#*
      .idea/
      .vscode/

      # Build output
      _build/
      target/
      node_modules/
      .direnv/
      result
      result-*

      # Secrets
      *.pem
      *.key
      .env
      .env.*
    '';
  };
}
