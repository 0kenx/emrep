# Publishing emrep

The release workflow builds with Zig 0.17.1. GitHub hosts the source archive
and native binaries for x86_64 and aarch64 on Linux (musl) and macOS.

## Release a version

1. Set the release number in `VERSION` and `build.zig.zon`, and update
   `CHANGELOG.md`. The CLI reads its version from `VERSION` at build time.
2. Run `./scripts/check-version-sync.sh`, `just fmt-check`, and `just test`.
3. Commit the release files. To rehearse a build on a branch, run **Release**
   from the Actions tab using **Run workflow**. The archives and checksum list
   are available as workflow artifacts.
4. When ready to publish, tag the release commit and push that tag.

```sh
tag="v$(cat VERSION)"
git tag "$tag"
git push origin "$tag"
```

A matching tag push publishes a GitHub Release after all four binaries pass
their native tests and smoke checks. Each binary archive contains `bin/emrep`,
the manual page, project documentation, and the MIT license. Git must be on
the user's PATH. Download the archives and `checksums.txt` together and run
`sha256sum -c checksums.txt` (or `shasum -a 256 -c checksums.txt` on macOS).

## Package managers

From the matching release checkout, render the package files using the
published source archive's SHA-256.

```sh
./scripts/render-packaging.sh --repo 0kenx/emrep --checksums-file checksums.txt
```

Find the Homebrew formula, Arch PKGBUILD, Alpine APKBUILD, and Debian source
packaging under `packaging/rendered/<version>/`. Submit these to the appropriate
tap or distribution separately. For Debian, extract the source tarball, copy
the rendered `debian/` into the source tree, and place a copy of the archive
beside the tree named `emrep_<version>.orig.tar.gz` before running
`dpkg-buildpackage -us -uc`.

For Nix, `nix build` builds the default package, `nix run . -- --version`
runs it, and `nix-build` uses the non-flake package with a nixpkgs providing
`zig_0_17`. The flake also exports `packages.<system>.emrep` and
`overlays.default`.
