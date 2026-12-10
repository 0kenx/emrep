{
  description = "Normalize dashes and source comment banners in Git worktrees";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs = { self, nixpkgs }:
    let
      eachSystem = nixpkgs.lib.genAttrs [
        "x86_64-linux" "aarch64-linux" "x86_64-darwin" "aarch64-darwin"
      ];
    in {
      packages = eachSystem (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.stdenvNoCC.mkDerivation {
            name = "emrep";
            src = self;
            nativeBuildInputs = [ pkgs.zig_0_17 pkgs.makeWrapper ];
            buildPhase = ''
              export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
              zig build --release=fast --prefix "$out"
            '';
            doCheck = true;
            checkPhase = "zig build test";
            installPhase = ''
              wrapProgram "$out/bin/emrep" --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.git ]}
            '';
          };
        });

      devShells = eachSystem (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.mkShell {
            packages = [ pkgs.zig_0_17 pkgs.git pkgs.just ];
          };
        });
    };
}
