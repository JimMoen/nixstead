# kitty terminal configuration.
#
# The application itself is installed by Homebrew cask (it is a GUI app and
# needs a proper bundle), so only the configuration is generated here.
#
# The settings below are the active subset retained from the previous Arch
# configuration. Everything deliberately dropped is called out in a comment.
{ config, lib, ... }:
let
  cfg = config.invesgate.home.kitty;
in
{
  options.invesgate.home.kitty = {
    enable = lib.mkEnableOption "kitty terminal configuration";
  };

  config = lib.mkIf cfg.enable {
    programs.kitty = {
      enable = true;

      # Generate configuration only. Without this, home-manager would also
      # install pkgs.kitty, and `kitty` in a shell would launch a second,
      # differently-updated build than the app bundle.
      package = null;

      font = {
        name = "Sarasa Mono SC";
        size = 15;
      };

      settings = {
        # Appearance
        background_opacity = "0.70";
        background_blur = 64;
        macos_option_as_alt = "right";

        # Sarasa's ligatures shift CJK glyphs off the terminal grid, which
        # breaks alignment in mixed Chinese/Latin output.
        disable_ligatures = "always";

        # Cursor
        cursor_shape = "beam";
        cursor_beam_thickness = "1.5";
        cursor_stop_blinking_after = 0;
        cursor_trail = 1;
        cursor_trail_decay = "0.2 0.3";
        cursor_trail_start_threshold = 5;

        # Scrolling. `momentum_scroll` from the Arch config is deliberately
        # absent: macOS provides native momentum scrolling, so kitty ignores the
        # option there.
        scrollback_lines = -1;
        touch_scroll_multiplier = "2.5";
        pixel_scroll = "yes";

        # Windows and tabs
        enabled_layouts = "horizontal,vertical,fat,grid";
        confirm_os_window_close = -1;
        tab_bar_style = "separator";
        tab_title_template = "{fmt.fg.red}{index}{fmt.fg.tab}: {title}  {fmt.bold}{fmt.fg._cb1ed1}{tab.active_exe}{fmt.fg.tab}{fmt.nobold}";

        # Notifications. The Arch config shelled out to `notify-send`, which
        # does not exist on macOS; the default `notify` action already posts a
        # native notification, so only the mode and the threshold are kept.
        # This needs shell integration, which home-manager wires into zsh.
        notify_on_cmd_finish = "invisible 2.0";

        term = "xterm-256color";

        # Icon glyphs (lsd file icons, prompt symbols, powerline separators) come
        # from the symbols-only Nerd Font installed by invesgate.system.fonts.
        symbol_map = "U+23FB-U+23FE,U+2887,U+2B58,U+E000-U+E00A,U+E0A0-U+E0A3,U+E0B0-U+E0C8,U+E0CA,U+E0CC-U+E0D2,U+E0D4,U+E0D6-U+E0D7,U+E200-U+E2A9,U+E300-U+E3E3,U+E5FA-U+E6B7,U+E700-U+E8EF,U+F000-U+F2FF,U+F300-U+F372,U+F400-U+F533,U+F0001-U+F1AF0 Symbols Nerd Font Mono";
      };

      # Migrated from the Arch configuration. kitty_mod is cmd on macOS, which
      # is why these keep working without rewriting them: kitty_mod+. is cmd+.
      #
      # Dropped from that file: `map print_screen|f9|f10 discard_event`, which
      # existed to hand those keys to the Linux window manager.
      keybindings = {
        # Command+Shift+Enter rather than Command+Enter: WeChat uses Command+Enter
        # to send a message, so kitty must not claim it. The Karabiner rule for
        # Command+Shift+Enter launches kitty with
        # `--single-instance --instance-group=main`, which lands in this same
        # action; the binding keeps the behaviour when the key reaches kitty
        # directly instead of going through Karabiner.
        "cmd+shift+enter" = "new_os_window";

        # Scrollback and scrolling
        "ctrl+alt+p" = "scroll_page_up";
        "ctrl+alt+n" = "scroll_page_down";
        "ctrl+alt+a" = "scroll_home";
        "ctrl+alt+e" = "scroll_end";
        "kitty_mod+/" = "search_scrollback";

        # Windows and tabs
        "ctrl+alt+'" = "next_window";
        "ctrl+alt+\"" = "previous_window";
        "kitty_mod+." = "next_tab";
        "kitty_mod+," = "previous_tab";
        "kitty_mod+right" = "move_tab_forward";
        "kitty_mod+left" = "move_tab_backward";
        "ctrl+f2" = "detach_window";
        "ctrl+f3" = "detach_window new-tab";
        "ctrl+f4" = "detach_window ask";
        "kitty_mod+alt+l" = "next_layout";

        # Clearing. ctrl+l keeps the scrollback, kitty_mod+l drops it too.
        "ctrl+l" = "clear_terminal scroll active";
        "kitty_mod+l" = "combine : clear_terminal scroll active : clear_terminal scrollback active";
      };
    };
  };
}
