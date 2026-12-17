{ lib }:
rec {
  getDirContentByType =
    type: path:
    let
      contents = if builtins.pathExists path then builtins.readDir path else { };
    in
    builtins.filter (name: contents.${name} == type) (builtins.attrNames contents);

  getFolderNames = getDirContentByType "directory";

  getFolderPaths = path: builtins.map (name: path + "/${name}") (getFolderNames path);

  getNixFilePaths =
    path:
    builtins.map (name: path + "/${name}") (
      builtins.filter (lib.hasSuffix ".nix") (getDirContentByType "regular" path)
    );
}
