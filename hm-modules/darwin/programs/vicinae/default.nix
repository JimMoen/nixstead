{ config, lib, ... }:
{
  options.invesgate.home.vicinae.enable = lib.mkEnableOption "writable Vicinae settings";

  config = lib.mkIf config.invesgate.home.vicinae.enable {
    # Link the directory so GUI saves can replace settings.json atomically.
    home.file.".config/vicinae".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.config/nixstead/config/vicinae";
  };
}
