# Yazi terminal file manager.
#
# nixpkgs' yazi package is a wrapper that already puts the preview/search tools
# on PATH: fd, ripgrep, fzf, zoxide, 7zz, ffmpeg, ImageMagick, Poppler, jq,
# chafa, and resvg. The shell wrapper named `y` lets yazi change the caller's
# working directory on exit.
{
  config,
  lib,
  ...
}:
let
  cfg = config.invesgate.home.yazi;

  # "Go forward": the hovered file opens, the hovered directory is entered.
  # `enter' is a no-op on a file, and `open' on a directory runs the folder
  # rule's primary opener instead of walking in, so the two commands are chained
  # in that order. Every key that means "forward" shares this one body.
  forward = on: {
    inherit on;
    run = [
      "open"
      "enter"
    ];
    desc = "Open the file, or enter the directory";
  };
in
{
  options.invesgate.home.yazi = {
    enable = lib.mkEnableOption "yazi terminal file manager";
  };

  config = lib.mkIf cfg.enable {
    programs.yazi = {
      enable = true;
      enableZshIntegration = true;
      shellWrapperName = "y";

      # Only what differs from Yazi's own defaults is named here. Those defaults
      # are not cosmetic: they carry archive extraction, trash handling and the
      # catch-all rule, and they are merged key by key underneath this file.
      settings = {
        mgr = {
          sort_by = "natural";
          sort_dir_first = true;
          show_hidden = false;
          show_symlink = true;
          scrolloff = 5;
        };

        preview = {
          tab_size = 2;
          max_width = 1000;
          max_height = 1000;
          image_filter = "triangle";
          image_quality = 75;
        };

        opener = {
          # Yazi runs the first opener of the matched rule for a plain `open`, and
          # no shell command can mean "walk into this directory" - the key binding
          # appends `enter` for that. Folders therefore get a no-op primary;
          # without it `open` falls back to the `edit` opener that upstream lists
          # first for folders, which silently starts an editor and looks like the
          # key did nothing (reported 2026-10-15).
          none = [
            {
              run = "true";
              desc = "Nothing";
            }
          ];
          play = [
            {
              run = "open -a IINA %s";
              desc = "Play with IINA";
              orphan = true;
              "for" = "macos";
            }
          ];
          quicklook = [
            {
              run = "qlmanage -p %s >/dev/null 2>&1";
              desc = "Quick Look";
              orphan = true;
              "for" = "macos";
            }
          ];
          open = [
            {
              run = "open %s";
              desc = "Open with default application";
              orphan = true;
              "for" = "macos";
            }
          ];
          reveal = [
            {
              run = "open -R %s";
              desc = "Reveal in Finder";
              orphan = true;
              "for" = "macos";
            }
          ];
        };

        # Prepended, not assigned to `rules`: assigning replaces Yazi's entire
        # list. A rule needs `mime` or `url`; a bare `name` was accepted by
        # older releases but makes 26.x abort with "at least one of `url` or
        # `mime` must be specified" (hit on 2026-10-15).
        open.prepend_rules = [
          {
            mime = "folder/*";
            use = [
              "none"
              "open"
              "edit"
              "reveal"
            ];
          }
          {
            mime = "text/*";
            use = [
              "edit"
              "open"
              "quicklook"
              "reveal"
            ];
          }
          {
            mime = "application/{json,ndjson,javascript,wine-extension-ini}";
            use = [
              "edit"
              "open"
              "quicklook"
              "reveal"
            ];
          }
          {
            mime = "inode/{empty,x-empty}";
            use = [
              "edit"
              "open"
              "reveal"
            ];
          }
          {
            mime = "image/*";
            use = [
              "quicklook"
              "open"
              "reveal"
            ];
          }
          {
            mime = "{audio,video}/*";
            use = [
              "play"
              "quicklook"
              "open"
              "reveal"
            ];
          }
          {
            mime = "application/pdf";
            use = [
              "quicklook"
              "open"
              "reveal"
            ];
          }
        ];
      };

      keymap = {
        mgr.prepend_keymap = [
          {
            on = [ "<C-n>" ];
            run = "arrow 1";
            desc = "Move down";
          }
          {
            on = [ "<C-p>" ];
            run = "arrow -1";
            desc = "Move up";
          }
          (forward [ "<C-f>" ])
          {
            on = [ "<C-b>" ];
            run = "leave";
            desc = "Parent directory";
          }
          (forward [ "<Enter>" ])
          (forward [ "l" ])
          (forward [ "<Right>" ])
          {
            on = [ "<C-a>" ];
            run = "arrow -999999";
            desc = "First file";
          }
          {
            on = [ "<C-e>" ];
            run = "arrow 999999";
            desc = "Last file";
          }
          {
            on = [ "<C-d>" ];
            run = "arrow 50%";
            desc = "Half page down";
          }
          {
            on = [ "<C-u>" ];
            run = "arrow -50%";
            desc = "Half page up";
          }
          {
            on = [ "<C-g>" ];
            run = "escape";
            desc = "Cancel";
          }
          (forward [
            "<C-x>"
            "<C-f>"
          ])
          {
            on = [
              "<C-x>"
              "o"
            ];
            run = "open --interactive";
            desc = "Choose opener";
          }
          {
            on = [
              "<C-x>"
              "b"
            ];
            run = "tab_switch 1 --relative";
            desc = "Next tab";
          }
          {
            on = [
              "<C-x>"
              "p"
            ];
            run = "tab_switch -1 --relative";
            desc = "Previous tab";
          }
          {
            on = [
              "<C-x>"
              "t"
            ];
            run = "tab_create --current";
            desc = "New tab";
          }
          {
            on = [
              "<C-x>"
              "k"
            ];
            run = "close";
            desc = "Close tab";
          }
          {
            on = [
              "<C-x>"
              "q"
            ];
            run = "quit";
            desc = "Quit";
          }
          {
            on = [
              "<C-x>"
              "<C-c>"
            ];
            run = "quit";
            desc = "Quit";
          }
        ];

        input.prepend_keymap = [
          {
            on = [ "<C-b>" ];
            run = "move -1";
            desc = "Move left";
          }
          {
            on = [ "<C-f>" ];
            run = "move 1";
            desc = "Move right";
          }
          {
            on = [ "<C-a>" ];
            run = "move -9999";
            desc = "Beginning of input";
          }
          {
            on = [ "<C-e>" ];
            run = "move 9999";
            desc = "End of input";
          }
          {
            on = [ "<C-h>" ];
            run = "backspace";
            desc = "Delete backward";
          }
          {
            on = [ "<C-d>" ];
            run = "delete 1";
            desc = "Delete forward";
          }
          {
            on = [ "<C-u>" ];
            run = "kill bol";
            desc = "Kill to beginning";
          }
          {
            on = [ "<C-k>" ];
            run = "kill eol";
            desc = "Kill to end";
          }
          {
            on = [ "<C-g>" ];
            run = "escape";
            desc = "Cancel";
          }
        ];
      };
    };
  };
}
