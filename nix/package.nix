{ lib, stdenvNoCC, zig_0_17, makeWrapper, git, src ? lib.cleanSourceWith {
  src = lib.cleanSource ../.;
  filter = path: _: !(builtins.elem (baseNameOf path) [ ".direnv" ".zig-cache" "zig-out" "rendered" ]);
} }:

stdenvNoCC.mkDerivation {
  pname = "emrep";
  version = lib.removeSuffix "\n" (builtins.readFile ../VERSION);
  inherit src;
  nativeBuildInputs = [ zig_0_17 makeWrapper ];
  dontConfigure = true;
  buildPhase = ''
    runHook preBuild
    export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
    zig build --release=fast --prefix "$out"
    runHook postBuild
  '';
  doCheck = true;
  checkPhase = ''
    runHook preCheck
    zig build test
    runHook postCheck
  '';
  installPhase = ''
    runHook preInstall
    wrapProgram "$out/bin/emrep" --prefix PATH : ${lib.makeBinPath [ git ]}
    runHook postInstall
  '';
  meta = {
    description = "Normalize dashes and source comment banners in Git working trees";
    homepage = "https://github.com/0kenx/emrep";
    license = lib.licenses.mit;
    mainProgram = "emrep";
    platforms = lib.platforms.linux ++ lib.platforms.darwin;
  };
}
