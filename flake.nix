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
            emrep = pkgs.callPackage ./nix/package.nix { src = self; };
        in {
          inherit emrep;
          default = emrep;
        });

      apps = eachSystem (system: {
        default = {
          type = "app";
          program = "${self.packages.${system}.emrep}/bin/emrep";
        };
      });

      overlays.default = final: _: {
        emrep = final.callPackage ./nix/package.nix { src = self; };
      };

      devShells = eachSystem (system:
        let pkgs = nixpkgs.legacyPackages.${system};
        in {
          default = pkgs.mkShell {
            packages = [ pkgs.zig_0_17 pkgs.git pkgs.just ];
          };
        });
    };
}
