# emrep

Run `direnv allow` to enter the pinned Zig 0.17 development environment.
`just build` produces `zig-out/bin/emrep` in ReleaseFast mode. Alternatively,
`nix build` produces `result/bin/emrep`.

Run the binary from a Git working tree. By default it applies both rules to
tracked files under the current directory. `--dashes-only` and
`--comments-only` select individual passes. Add `--check` to report affected
paths on stderr without writing. Exit codes are 0 for success, 1 for formatting
drift in check mode, and 2 for errors.

- The dash pass replaces UTF-8 em dashes (U+2014) with en dashes (U+2013)
  across the source and documentation extensions in the Mitos/Sigid recipe.
- The comment pass recognizes line-oriented `// ` banners in `.rs`, `.js`,
  `.jsx`, `.ts` and `.tsx`. For example, `// -- Setup --` becomes
  `// ======== Setup ========`. It also collapses three-line headings with
  matching indentation and equals-sign rules above and below the title.
  Standalone rules are preserved. TSX receives only the comment pass.
- Both passes skip symlinks, missing files, the vendored curve25519-dalek-4
  tree, and Sigid's pinned Scalar 1.65.1 JavaScript bundle. Changed files
  are replaced atomically and retain their permission bits.

`just fmt` runs Zig formatting and both passes. `just fmt-check` runs their
read-only checks. `just test` exercises the normalization rules.

Download platform archives and SHA-256 checksums from [GitHub Releases](https://github.com/0kenx/emrep/releases).
Maintainers can find the release and package-manager instructions in the [publishing guide](docs/PUBLISHING.md).

Licensed under the [MIT License](LICENSE).
