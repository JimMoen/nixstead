# Package overlays applied to every host package set.
#
# Each directory under this path is one independently owned overlay. Directory
# names are read in lexical order, so numeric prefixes make evaluation order
# explicit without making this file know which overlays exist.
#
# Keep package-set differences here instead of importing another nixpkgs
# instance from a consuming module. Explain the reason and the source of any
# package that moves away from the host's release branch in the overlay.
{
  inputs,
  lib,
}:
lib.composeManyExtensions (
  map (name: import (./. + "/${name}") { inherit inputs lib; }) (lib.invesgate.getFolderNames ./.)
)
