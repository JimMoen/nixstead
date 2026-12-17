{ lib, ... }:
{
  imports = lib.invesgate.getFolderPaths ./.;
}
