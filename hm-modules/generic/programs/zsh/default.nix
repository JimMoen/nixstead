# Shell configuration.
#
# oh-my-zsh is used for its theme and plugin ecosystem; home-manager has an
# official module for it, so nothing is vendored here.
{
  config,
  inputs,
  lib,
  pkgs,
  ...
}:
let
  cfg = config.invesgate.home.zsh;
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  zshDataDir = "${config.xdg.dataHome}/zsh";
  historyFile = "${zshDataDir}/zsh_history";
  directoryHistoryBase = "${zshDataDir}/directory_history";

  omzPlugins = [
    # Git workflows.
    "git"
    "gh"
    "gitignore"

    # Daily shell behavior.
    "per-directory-history"
    "sudo"
    "cp"
    "rsync"
    "safe-paste"
    "systemadmin"

    # Documentation and common command helpers.
    "man"
    "colored-man-pages"
    "command-not-found"
    "colorize"
    "themes"
    "urltools"

    # Language and project tooling. The Yarn plugin's `y` alias is removed
    # below because `y` is the Yazi shell wrapper.
    "rust"
    "uv"
    "jira"
    "pj"
    "tailscale"
    "yarn"
    "npm"

    # Containers and orchestration.
    "docker"
    "docker-compose"
    "kubectl"
    "minikube"

    # History, clipboard, and interactive completion.
    "history"
    "copybuffer"
    "copypath"
    "zsh-interactive-cd"
  ]
  ++ lib.optionals isLinux [
    # These aliases are meaningful on NixOS, but not on macOS.
    "systemd"
  ];
in
{
  options.invesgate.home.zsh = {
    enable = lib.mkEnableOption "zsh";

    omzTheme = lib.mkOption {
      type = lib.types.str;
      default = "ys";
      description = "Oh My Zsh theme loaded for interactive shells.";
    };
  };

  config = lib.mkIf cfg.enable {
    programs.zsh = {
      enable = true;

      # XDG layout: .zshrc and friends live in ~/.config/zsh. Zsh itself only
      # ever reads $ZDOTDIR or $HOME, so home-manager leaves a one-line stub at
      # ~/.zshenv that sources the real file; everything else stays out of $HOME.
      dotDir = "${config.xdg.configHome}/zsh";

      enableCompletion = true;
      autosuggestion.enable = true;
      syntaxHighlighting.enable = true;

      oh-my-zsh = {
        enable = true;
        package = pkgs.oh-my-zsh.overrideAttrs (old: {
          version = inputs.oh-my-zsh.shortRev or old.version;
          src = inputs.oh-my-zsh;
        });
        theme = cfg.omzTheme;
        plugins = omzPlugins;
      };

      # Launchers can prepend their own bundled tools to PATH before zsh starts
      # (the Codex CLI does exactly that), which shadows the Nix-managed
      # versions of `rg`, `fd` and friends. Put the Nix profile back in front.
      # The conventional per-user bin directory follows it for app-managed
      # commands such as Herdr's `hc`.
      # `typeset -U` keeps PATH unique so nested shells do not grow it.
      envExtra = ''
        # Older terminal sessions can still export the removed installer stub.
        path=("''${path[@]:#''${HOME}/.nix-profile/bin}")
        ${lib.optionalString (!isLinux) ''
          # /etc/zshrc adds Homebrew only for interactive shells. Non-interactive
          # shells still need the Homebrew bin directory for CLI-only casks such
          # as 1Password's `op`.
          path=(
            "/opt/homebrew/bin"
            "/opt/homebrew/sbin"
            $path
          )
          typeset -U path
        ''}
        path=(
          "/etc/profiles/per-user/''${USER}/bin"
          "''${XDG_DATA_HOME}/bin"
          "''${HOME}/.local/bin"
          $path
        )
        # Set these before oh-my-zsh loads per-directory-history. The plugin
        # captures HISTFILE at load time, while Home Manager applies its
        # history settings after sourcing oh-my-zsh.
        export HISTFILE="${historyFile}"
        export HISTORY_BASE="${directoryHistoryBase}"
        typeset -U path
      '';

      history = {
        # History is data, not configuration: keep it out of the config tree.
        path = historyFile;
        size = 500000;
        save = 500000;
        share = true;
        extended = true;
        ignoreSpace = true;
      };

      shellAliases = {
        # lsd-based listings.
        ls = "lsd";
        la = "lsd -a";
        lh = "lsd -lh";
        ll = "lsd -alh";
        l = "lsd -alh";

        # Deliberate guard: `rm` is disabled in interactive shells and must be
        # called as `\rm`. Scripts are unaffected.
        rm = ''echo "rm is disabled; use \\rm to delete."; false'';

        ht = "htop";
        of = "open .";
        jvav = "java";

        # Removes build artifacts of the RocksDB / QUIC / jq dependencies.
        cleclib = "\\rm -rf _build/default/lib/rocksdb _build/default/lib/quicer _build/default/lib/jq";
      }
      // lib.optionalAttrs isLinux {
        lb = "lsblk -o NAME,TRAN,VENDOR,SIZE,HOTPLUG,STATE,FSTYPE,FSSIZE,FSAVAIL,FSUSE%,LABEL,PARTLABEL,MOUNTPOINT,PARTUUID,PHY-SEC,LOG-SEC,ALIGNMENT";
        lbv = "lsblk -d -o NAME,VENDOR,MODEL";
      };

      initContent = lib.mkMerge [
        (lib.mkOrder 100 ''
          # /etc/zshrc prepends Homebrew's prefix (nix-darwin's shell integration),
          # and .zshenv has already run by then, so re-assert the Nix profile here:
          # `rg`, `fd`, `lsd`, … must keep resolving to the versions this
          # repository manages even when Homebrew ships a command of the same name.
          # App-managed commands follow the Nix profile and must not shadow it.
          path=(
            "/etc/profiles/per-user/''${USER}/bin"
            "''${HOME}/.local/bin"
            $path
          )
          typeset -U path

          # oh-my-zsh's checkout is read-only inside the Nix store, so its
          # self-update must not be advertised.
          zstyle ':omz:update' mode disabled

          # `omz update` expects a mutable git checkout. Keep the other
          # subcommands available, but point manual updates at the supported
          # Nix-managed upgrade path instead of emitting a wall of git errors.
          if (( ''${+functions[omz]} )); then
            functions -c omz _nix_omz
            omz() {
              if [[ ''${1:-} == update ]]; then
                print -u2 "oh-my-zsh is managed by Nix; run scripts/upgrade.sh from nix-config."
                return 1
              fi
              _nix_omz "$@"
            }
          fi

          autoload -U select-word-style
          select-word-style bash
        '')

        # Home Manager writes shell aliases at priority 1100. oh-my-zsh loads
        # its Git plugin after that, so overrides for plugin aliases belong
        # here. The Yarn plugin supplies `y`, but `y` is the Yazi wrapper.
        (lib.mkOrder 1150 ''
          unalias y 2>/dev/null || true
          alias gloga="git log --decorate --graph --all --format='%C(auto)%h %G?%C(auto)%d %s'"
        '')
      ];
    };

    # Per-directory history is data, so keep it out of the repository and under
    # XDG_DATA_HOME.
    xdg.dataFile."zsh/directory_history/.keep".text = "";

    # zoxide provides `z` (jump) and `zi` (interactive jump).
    programs.zoxide = {
      enable = true;
      enableZshIntegration = true;
      package = pkgs.zoxide;
    };

    # Ctrl+R history search, Ctrl+T file finder, Alt+C directory jump.
    programs.fzf = {
      enable = true;
      enableZshIntegration = true;
      package = pkgs.fzf;
    };

    # Per-directory development environments.
    programs.direnv = {
      enable = true;
      enableZshIntegration = true;
      nix-direnv.enable = true;
    };
  };
}
