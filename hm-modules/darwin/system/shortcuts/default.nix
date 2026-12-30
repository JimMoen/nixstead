{ config, lib, ... }:
let
  cfg = config.invesgate.home.shortcuts;
  plist = value: lib.escapeShellArg (lib.generators.toPlist { escape = true; } value);

  # Karabiner sends F19 on a standalone Command+Shift tap. macOS requires
  # a non-modifier key for "Select next source in Input menu".
  nextSource = {
    enabled = true;
    value = {
      type = "standard";
      parameters = [
        65535
        80
        0
      ];
    };
  };
in
{
  options.invesgate.home.shortcuts.enable =
    lib.mkEnableOption "macOS input source and Spotlight shortcuts";

  config = lib.mkIf cfg.enable {
    # Merge just the input source and Spotlight entries. Writing the whole
    # AppleSymbolicHotKeys dictionary would discard unrelated shortcuts.
    home.activation.macShortcuts = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      run /usr/bin/defaults write com.apple.symbolichotkeys AppleSymbolicHotKeys -dict-add \
        61 ${plist nextSource} 64 ${plist { enabled = false; }}
      run /System/Library/PrivateFrameworks/SystemAdministration.framework/Resources/activateSettings -u
    '';
  };
}
