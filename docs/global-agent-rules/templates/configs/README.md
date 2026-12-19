# Linter / formatter / commitlint config templates

Copy the matching files into a new repo (rename to the target name) alongside the CI workflows in `../workflows/README.md`.

| Stack | Template | Destination | Setup |
|---|---|---|---|
| Swift | `swiftlint.template.yml` | `.swiftlint.yml` | Adjust `included` paths. `file_length` enforces the 400-line gate. |
| Swift | `swiftformat.template` | `.swiftformat` | — |
| TypeScript / Biome | `biome.template.json` | `biome.json` | `git submodule add https://github.com/qtmleap/biome-plugins.git biome-plugins` (optional Zod rules live there). Without the submodule, remove `extends` and `plugins`. |
| Rust | `rustfmt.template.toml` | `rustfmt.toml` | Matches `qtmleap/rust-lints`. |
| Rust | `clippy.template.toml` | `clippy.toml` | Matches `qtmleap/rust-lints`. |
| Rust | `dylint.template.toml` | `dylint.toml` | Needs `[workspace.metadata.dylint]` pointing to `https://github.com/qtmleap/rust-lints`. |
| Python | `ruff.template.toml` | `ruff.toml` | Standalone ruff config. |
| Python (uv) | `pyproject-lint.template.toml` | append to `pyproject.toml` | Ruff + mypy + pytest; use instead of `ruff.toml`. |
| All | `commitlintrc.template.yaml` | `.commitlintrc.yaml` | Same as `../workflows/commitlintrc.template.yaml` (12 types, 128 chars). |
