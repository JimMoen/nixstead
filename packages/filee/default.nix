{
  fetchurl,
  lib,
  makeWrapper,
  stdenv,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "filee";
  version = "2.5.0";

  src = fetchurl {
    url = "https://github.com/KnifeLemon/Filee/releases/download/v${finalAttrs.version}/Filee-${finalAttrs.version}-osx-arm64.tar.gz";
    hash = "sha256-KUQmilBHDA4OJiECRAzPpcvq5oP0bHADdYulIyWVK9w=";
  };

  sourceRoot = "Filee-${finalAttrs.version}-osx-arm64";
  dontBuild = true;
  dontFixup = true;
  dontPatch = true;

  nativeBuildInputs = [ makeWrapper ];

  installPhase = ''
    runHook preInstall
    mkdir -p $out/Applications
    cp -R Filee.app $out/Applications/
    makeWrapper $out/Applications/Filee.app/Contents/MacOS/filee-cli $out/bin/filee
    runHook postInstall
  '';

  meta = {
    description = "Drag-and-drop file converter";
    homepage = "https://github.com/KnifeLemon/Filee";
    license = lib.licenses.mit;
    sourceProvenance = [ lib.sourceTypes.binaryNativeCode ];
    platforms = [ "aarch64-darwin" ];
  };
})
