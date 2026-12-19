# GitHub Actions workflow templates

Every repository has exactly two workflows:

- `.github/workflows/integration.yaml`: PR / push checks (the 5 mandatory CI gates below, plus typecheck / build).
- `.github/workflows/deployment.yaml`: release / deploy, triggered by tags, branches or `workflow_dispatch`.

To use a template, copy the pair for your stack, rename it to those two filenames, and replace the
`<PLACEHOLDER>` values. Comments at the top of each template list its placeholders and secrets.

## The 5 mandatory CI gates (every `integration.yaml`)

Every repository's `integration.yaml` must run all five gates. They are already wired into the 8 `integration.*` templates; when a stack has no template, add them by hand.

| # | Gate | What it does | Stack tooling |
|---|------|--------------|---------------|
| 1 | **Linter** | Static analysis, warnings as errors | SwiftLint (`--strict`), Biome (`biome check`), clippy (`-D warnings`), ruff (`ruff check`), `go vet`, `terraform validate` |
| 2 | **Formatter check** | Fails when files are not formatted | swift-format / SwiftFormat (`--lint`), Biome, `cargo fmt --check`, `ruff format --check`, `gofmt -l`, `terraform fmt -check` |
| 3 | **400-line max file length** | Step `Check max file length (400 lines)` in the lint job. Scans `git ls-files` for the stack's extensions (so build / dependency dirs and untracked files are ignored), skips generated / vendored paths and emits `::error file=...` per offender | `MAX_LINES` and `EXCLUDE_REGEX` are step `env` values, so a repo can tune them locally |
| 4 | **Tests** | Automated tests | `swift test` / `xcodebuild test`, `bun test`, `cargo test`, `pytest`, `go test -race` |
| 5 | **Commitlint** | `commitlint` job on PR range (`--from/--to`) and pushes (`--last`) | Uses the repo's own config when present, else the canonical qtmleap rules |

**Gate 3 — pair the CI step with the in-editor / lint-time rule** so the same 400-line limit fails early:

- TypeScript / Biome: adopt the `qtmleap/biome-plugins` submodule (`max-file-lines.grit` + `preset.json`); check out with `submodules: recursive` (see the commented line in the TS templates). The CI step skips `biome-plugins/` itself.
- Rust: adopt `qtmleap/rust-lints` (`max_file_lines`).
- Swift: `.swiftlint.yml` with `file_length: { warning: 400, error: 500, ignore_comment_only_lines: true }`.
- Python / Go / Terraform: the CI step is the enforcement point.

**Gate 5 — commitlint config.** `commitlintrc.template.yaml` is the canonical qtmleap `.commitlintrc.yaml` (extends `@commitlint/config-conventional`, `header-max-length` 128, `type-enum`: `build ui ci docs feat fix perf refactor revert format test chore`). The job looks for `.commitlintrc.yaml` / `.yml` / `.json` / `.commitlintrc` / `commitlint.config.{mjs,cjs,js,mts,ts}` in the repo and passes it via `--config`. If none exists, it writes the same rules to `$RUNNER_TEMP/commitlint/commitlint.config.mjs`. In both cases `@commitlint/cli`, `@commitlint/config-conventional` and `conventional-changelog-conventionalcommits` are installed in `$RUNNER_TEMP/commitlint` and `NODE_PATH` points at its `node_modules`, so `extends: ['@commitlint/config-conventional']` resolves even for a repo-level `.commitlintrc.yaml`.

## Stack → template mapping

| # | Stack | `integration.yaml` | `deployment.yaml` | Required secrets / vars / environments |
|---|-------|--------------------|-------------------|----------------------------------------|
| 1 | iOS / iPadOS app (Xcode + Fastlane) | `integration.swift-app` | `deployment.ios-testflight` | env `testflight`: `TESTFLIGHT_ASC_KEY_ID`, `TESTFLIGHT_ASC_ISSUER_ID`, `TESTFLIGHT_ASC_KEY_CONTENT`, `TESTFLIGHT_MATCH_PASSWORD`, `TESTFLIGHT_MATCH_APP_CLIENT_ID` / `_PRIVATE_KEY` (fallbacks: `MATCH_GIT_TOKEN`, `MATCH_GIT_BASIC_AUTHORIZATION`, `QUANTUMLEAP_READ_TOKEN`). CI (optional): `QTMLEAP_APP_CLIENT_ID` / `_PRIVATE_KEY` or `QUANTUMLEAP_READ_TOKEN` |
| 2 | macOS app, Developer ID DMG | `integration.swift-app` | `deployment.macos-dmg` | env `release`: `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID`, `NOTARY_KEY_CONTENT`, `APPLE_TEAM_ID`, plus either `MACOS_CERTIFICATE_BASE64` / `MACOS_CERTIFICATE_PASSWORD` or `MATCH_PASSWORD` + match GitHub App (`vars.MATCH_GIT_URL`). Optional R2: `R2_ACCOUNT_ID`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY`, `vars.R2_BUCKET` |
| 3 | Swift Package (SwiftPM library) | `integration.swift-package` | `deployment.swift-package` | none (`GITHUB_TOKEN`) |
| 4 | Cloudflare Workers (Hono / Vite / Vinext) | `integration.cloudflare-workers` | `deployment.cloudflare-workers` | envs `staging` + `production`: `CLOUDFLARE_API_TOKEN`, `CLOUDFLARE_ACCOUNT_ID` |
| 5 | TypeScript / Bun service → Docker | `integration.ts-bun` | `deployment.ts-docker` | none for GHCR (`packages: write`). Optional: `vars.DEPLOY_COMPOSE_DIR` + env `production` (self-hosted Compose deploy) |
| 6 | TypeScript / Bun library (`@qtmleap/*`) | `integration.ts-bun` | `deployment.ts-package` | none (`GITHUB_TOKEN`, `packages: write`); `publishConfig.registry` = `npm.pkg.github.com` |
| 7 | Rust binary / CLI | `integration.rust` | `deployment.rust-release` | none (`GITHUB_TOKEN`); integration must keep its `workflow_call` trigger |
| 8 | Rust service → Docker | `integration.rust` | `deployment.rust-docker` | optional `GHCR_TOKEN` (falls back to `GITHUB_TOKEN`) |
| 9 | Python (uv) service → Docker | `integration.python` | `deployment.python-docker` | optional `GHCR_TOKEN` (falls back to `GITHUB_TOKEN`) |
| 10 | Python (uv) package | `integration.python` | `deployment.python-package` | none for GitHub Release. Optional PyPI: trusted publishing + env `pypi` |
| 11 | Go binary / service | `integration.go` | `deployment.go` | none (`GITHUB_TOKEN`); optional `GHCR_TOKEN` for the image block |
| 12 | Terraform / infrastructure | `integration.terraform` | `deployment.terraform` | `vars.AWS_ROLE_ARN`, `vars.AWS_REGION` (OIDC), env `production` with required reviewers. Manual `plan` → `apply` only |

Template filenames are `<kind>.<stack>.template.yaml`. All 20 workflow templates (plus the standalone `commitlintrc.template.yaml`, copied to `.commitlintrc.yaml`):

```
integration.swift-app          deployment.ios-testflight     deployment.macos-dmg
integration.swift-package      deployment.swift-package
integration.cloudflare-workers deployment.cloudflare-workers
integration.ts-bun             deployment.ts-docker          deployment.ts-package
integration.rust               deployment.rust-release       deployment.rust-docker
integration.python             deployment.python-docker      deployment.python-package
integration.go                 deployment.go
integration.terraform          deployment.terraform
```

## Runner selection

| Runner | When to use it |
|--------|----------------|
| `ubuntu-latest` | Portable default for Linux jobs (public repos, forks, anything outside `qtmleap`). |
| `[self-hosted, ubuntu-latest, docker]` | `qtmleap` org repos. These are containerised runners with about 4 GB RAM that talk to Docker-in-Docker. |
| `macos-15` | Default for Swift / Xcode jobs. Pick the latest stable Xcode with `ls /Applications/Xcode_*.app \| sort -V`. |
| `[self-hosted, macos-latest]` | The `qtmleap` self-hosted Mac. Toggle it via the commented `runs-on` line in the Swift templates. |

Rules for self-hosted runners:

- **Memory limit (4 GB):** cap the Node/Bun heap with `NODE_OPTIONS=--max-old-space-size=3072`, which the TS templates set. Avoid running heavy jobs in parallel, and use native arm64 runners such as `ubuntu-24.04-arm` instead of QEMU-emulated compiles.
- **Docker-in-Docker:** `services:` ports are published on the DinD host, not on `localhost`. Resolve the host from `DOCKER_HOST` (`tcp://<host>:2375`) and fall back to `127.0.0.1` on GitHub-hosted runners (see the snippet in `integration.ts-bun`). Map service ports to random host ports (`- 5432`) and read them back with `${{ job.services.<svc>.ports['5432'] }}`.
- **Fork PRs never run on self-hosted runners.** Guard those jobs with
  `if: github.event_name != 'pull_request' || github.event.pull_request.head.repo.full_name == github.repository`.
- **Never mutate global runner state.** Inject git credentials job-scoped with `GIT_CONFIG_COUNT` /
  `GIT_CONFIG_KEY_n` / `GIT_CONFIG_VALUE_n` (for example `http.https://github.com/qtmleap/QuantumLeap.git.extraheader`), never with `git config --global`. Check out with `persist-credentials: false`, create temporary keychains with an `if: always()` cleanup step, and back up and restore `~/.npmrc`.
- **`gh` CLI:** set `GH_TOKEN: ${{ github.token }}` explicitly on every step that calls `gh`, because self-hosted runners strip the ambient token.

## Shared conventions

- **Pinned action majors (keep fresh):** `actions/checkout@v7`, `actions/cache@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, `actions/create-github-app-token@acaece7d8da19e4b5d04e168913c70a76932682e # v3.5.0`, `actions/setup-go@v7`, `oven-sh/setup-bun@v2`, `cloudflare/wrangler-action@v4`, `docker/setup-qemu-action@v4`, `docker/setup-buildx-action@v4`, `docker/login-action@v4`, `docker/metadata-action@v6`, `docker/build-push-action@v7`, `astral-sh/setup-uv@v10`, `Swatinem/rust-cache@v2`, `hashicorp/setup-terraform@v4`, `aws-actions/configure-aws-credentials@v6`, `softprops/action-gh-release@v3`.
  - **Freshness check rule:** Whenever copying or updating workflows from these templates, verify upstream latest releases (`gh api repos/<owner>/<repo>/releases/latest --jq .tag_name` and tag commit SHA for SHA-pinned actions). If any action is outdated, update **both** the target repo's workflow **and** the corresponding template files in this directory + this `README.md`.
- **Integration workflows:** `permissions: { contents: read }` and
  `concurrency: { group: "${{ github.workflow }}-${{ github.event_name }}-${{ github.head_ref || github.ref }}", cancel-in-progress: true }`.
- **Deployment workflows:** always `cancel-in-progress: false`. Grant extra scopes per job (`contents: write`, `packages: write`) and repeat `contents: read` whenever you override job-level `permissions:`.
- **Commitlint:** install it in isolation with `bun add --cwd "$RUNNER_TEMP/commitlint" @commitlint/cli @commitlint/config-conventional conventional-changelog-conventionalcommits` and export `NODE_PATH="$RUNNER_TEMP/commitlint/node_modules"`, so it never touches the repo lockfile and never hits a 401 on private `@qtmleap/*` packages. Check PRs with `--from <base.sha> --to <head.sha>` (requires `fetch-depth: 0`) and pushes with `--last`. Config: see Gate 5 above.
- **Private SwiftPM (`qtmleap/QuantumLeap`):** use a short-lived GitHub App token (`actions/create-github-app-token`), with `QUANTUMLEAP_READ_TOKEN` as the fallback, injected through the scoped `GIT_CONFIG_*` header. Use `-scmProvider system` so `xcodebuild` resolves packages through the git CLI.
- **Secrets hygiene:** validate required secrets up front and fail fast. Mask derived values with `::add-mask::`. Write key files with `chmod 600` under `$RUNNER_TEMP` and delete them in `if: always()` steps.

See also: [`../configs/README.md`](../configs/README.md) for the matching linter/formatter/commitlint config templates.
