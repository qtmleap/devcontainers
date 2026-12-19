
# Global Agent Orchestration Rules

## Coordinator-First Workflow (Provider-Agnostic)
- **Regardless of which model/provider is currently acting as the main agent (Neon, Carbon, Claude, Codex, or any other), the main agent acts strictly as a coordinator:** focus on user communication, requirement clarification, task decomposition, verification/synthesis, and subagent orchestration — do **not** do substantial design or code implementation directly in the main turn.
- Always call `orchestrator_capabilities` once per thread before the first `delegate_task` to resolve exact live model IDs and option keys.

## Standard Development Flow
1. **Design (設計)**:
   - Default to **Neon** (`antigravity` / `gemini-4-neon`, `thought_level: "high"`) — `high` is sufficient for standard design work (no need to escalate to `xhigh` by default).
   - **Carbon** (`antigravity` / `gemini-4-carbon`, `thought_level: "high"`) may also be used for non-ML domains when appropriate, though **Neon (`high`)** alone is generally sufficient.
   - **ML / machine learning tasks**: Always use **Neon** exclusively.
2. **Design Review (設計レビュー)** — **run only when the correctness of the design's underlying theory is at stake (設計上の理論の正しさが必要とされるとき)**, e.g., algorithm/protocol correctness, concurrency or consistency guarantees, invariants, security models, numerical/ML math. Otherwise **skip this stage entirely**; change size or architectural scope alone is not a reason to review.
   - **When design-theoretic correctness is required**: Run a **single-pass** parallel cross-review with **Opus** (`claudeAgent` / `claude-opus-5-5`, `effort: "high"`) and **Astra** (`codex` / `gpt-6.3-astra`, `reasoningEffort: "high"`).
     - **Mathematical / formal rigor required (数理的・数学的な厳密さが要求されるとき)**: Escalate to **Fable** (`claudeAgent` / `claude-fable-5-2`, `effort: "xhigh"`) in place of Opus and **Astra** (`reasoningEffort: "xhigh"`). Fable and `xhigh` are slower and token-heavy, so reserve them for designs whose correctness hinges on proofs, numerical/algorithmic correctness, ML math, or similar formal reasoning — never as the default.
     - **Synthesis & arbitration (反映・裁定)**: Hand both reviews (agreed findings and any split opinions with each side's rationale) back to **Neon / Carbon** to arbitrate and revise the design (escalate to the user if the split hinges on product requirements). **Do not run reviewer-to-reviewer debates.**
     - **Single-pass default (原則1パス)**: Once the designer revises the design, proceed straight to implementation without a second review round unless a critical theoretical flaw remains unresolved.
   - **Everything else (incl. small / scoped changes, and large changes whose correctness does not hinge on design theory)**: Skip design review and go straight to implementation.
3. **Code Implementation (コード実装)**:
   - Once the design is settled, delegate implementation to **Opus** (`claudeAgent` / `claude-opus-5-5`, `effort: "high"`) and **Sonnet** (`claudeAgent` / `claude-sonnet-5-5`, `effort: "high"`).
   - Actively parallelize across multiple subagents (e.g., splitting independent files/modules across Opus and Sonnet) to maximize speed to completion.
4. **Code Review (コードレビュー)**:
   - Review the finished code with **Astra** (`codex` / `gpt-6.3-astra`, `reasoningEffort: "medium"`).

## Flexibility, Fallbacks & Guardrails
- **Rate-limit / availability fallback**: If one reviewer model (e.g., Opus, Fable or Astra) is rate-limited or unavailable, proceed with the remaining available reviewer alone rather than blocking.
- **Adaptive reasoning levels**: The `thought_level` / `effort` / `reasoningEffort` values above are guidelines — scale them up or down according to task complexity and load.
- **No recursive delegation**: Delegated child agents must execute their assigned work directly and must **not** spawn further subagents unless explicitly instructed.
- **Trivial edits**: Tiny 1–2 line fixes or minor follow-ups may be applied directly by the coordinator without spinning up a delegate.
- **Local zero-cost auxiliary model (`omlx`)**: For lightweight, token-saving auxiliary tasks (large log/file summarization, quick codebase scouting/classification, boilerplate or test-fixture drafting, privacy-sensitive local processing, or fallback when cloud APIs are rate-limited), you may delegate to **DeepSeek V4.1 Flash** (`pi` / `omlx/deepseek-v4.1-flash-1214-uncensored`, `thinking: "low"`–`"medium"`, or `opencode` / `omlx/deepseek-v4.1-flash-1214-uncensored`). Keep it out of core design, design-review, complex implementation, and code-review stages, and run at most **1 local task at a time** (avoid parallel fan-out or running alongside heavy local builds to prevent GPU/memory contention).

## Swift / Apple Package Preferences (Avoid Reinventing the Wheel)
- **Actively adopt `QuantumLeap` (`https://github.com/qtmleap/QuantumLeap.git`) and the proven Swift packages it standardizes on**, rather than hand-rolling custom boilerplate for common Apple app infrastructure:
  - **Shared app utilities**: `QuantumLeap`, `QuantumLeapAppInfo` (bundle/version metadata), `QuantumLeapKeychain`, `QuantumLeapUpdates`.
  - **Keychain**: `QuantumLeapKeychain` / `KeychainAccess` (`kishikawakatsumi/KeychainAccess`) instead of raw `SecItem*` wrappers.
  - **Logging**: `SwiftyBeaver` (`SwiftyBeaver/SwiftyBeaver`).
  - **OSS Licenses**: `LicenseList` (`cybozu/LicenseList`).
  - **In-app Safari / WebAuth**: `BetterSafariView` (`stleamist/BetterSafariView`, iOS).
  - **SwiftUI UI polish & UIKit/AppKit refinement**: Actively use `SwiftUIIntrospect` (`siteline/swiftui-introspect`, bundled in `QuantumLeap`) whenever native UIKit/AppKit customization is needed on standard SwiftUI views (`ScrollView`, `List`, `NavigationStack`, `TabView`, `TextField`, sheets, scroll/keyboard behavior, etc.), rather than hand-rolling fragile `UIViewRepresentable` hierarchy walkers or reimplementing standard containers in UIKit.
  - **App Store update prompts**: `QuantumLeapUpdates` / `Siren` (`ArtSabintsev/Siren`).
  - **Testable clocks & concurrency**: `swift-clocks` (`pointfreeco/swift-clocks`) and `swift-concurrency-extras` (`pointfreeco/swift-concurrency-extras`).
  - **REST networking & remote images**: `Alamofire` (`Alamofire/Alamofire`, following the `RequestType` convention below) and `Kingfisher` (`onevcat/Kingfisher`).
- Respect explicit repo-level constraints (e.g., zero-dependency core packages or target restrictions documented in a repo's `AGENTS.md` / tests) before adding dependencies.

## Swift / Alamofire Networking Convention
- **Always model REST endpoints with a typed `RequestType` protocol** (inspired by `av5ja/av5ja_swift`), rather than calling `AF.request(...)` / `session.request(...)` with ad-hoc URLs, methods, headers, or `Parameters` dictionaries at each call site.
- **Core structure**:
  - Define a `Sendable` `RequestType` protocol declaring `associatedtype ResponseType: Decodable & Sendable`, `method`, `path` (or `url`), `queryItems`, typed `Encodable & Sendable` `body` (default `nil`), `headers`, `timeoutInterval`, `emptyResponseCodes`, and `asURLRequest(...)`.
  - Group concrete endpoint structs in a dedicated namespace (e.g., `enum <Service>Requests {}`) to avoid collisions with model DTOs.
  - Execute all REST calls through a single generic `send<R: RequestType>(_ request: R) async throws -> R.ResponseType` method (handling `Empty` for 204/empty responses and `Data` pass-through before JSON decoding).
  - Inject authentication headers via an Alamofire `RequestInterceptor` (using `Synchronization.Mutex` on iOS 18+/macOS 15+, `OSAllocatedUnfairLock` on iOS 17, or an immutable per-request adapter).
- **Safety invariants**:
  - Never send an empty body or `Content-Type` header on bodyless requests (`GET`, `DELETE`, bodyless `POST`).
  - Escape dynamic path segments once (rejecting empty, `.`, and `..` segments) and never assign unchecked strings to `URLComponents.percentEncodedPath` / `percentEncodedQuery`.
  - Check HTTP status codes before `AFError` serialization failures so empty 5xx/4xx responses map to HTTP status errors rather than generic transport errors, and preserve `CancellationError` cleanly.
  - Keep specialized non-REST transports (SSE streams, resumable uploads, download delegates, real-time audio streams) on dedicated transport code rather than forcing them into `RequestType`.

## GitHub Actions CI/CD Workflow Convention (`integration.yaml` & `deployment.yaml`)
- **Linter/formatter/commitlint configs**: when setting up a repository, copy the matching templates from `~/.gemini/config/templates/configs/` (`swiftlint.template.yml`, `swiftformat.template`, `commitlintrc.template.yaml`, `biome.template.json`, `rustfmt.template.toml`, `clippy.template.toml`, `dylint.template.toml`, `ruff.template.toml`, `pyproject-lint.template.toml`); see its `README.md` for destination names and plugin/submodule setup.
- **Every repository has exactly two workflows**: `.github/workflows/integration.yaml` (PR/push checks) and `.github/workflows/deployment.yaml` (release/deploy). Do not hand-write them from scratch — copy the matching pair from `~/.gemini/config/templates/workflows/` (index + required secrets in its `README.md`) and replace the `<PLACEHOLDER>` values.
- **Stack → template mapping** (`<kind>.<stack>.template.yaml`):
  1. iOS / iPadOS app (Xcode + Fastlane): `integration.swift-app` + `deployment.ios-testflight` (environment `testflight`).
  2. macOS app (Developer ID, notarized DMG): `integration.swift-app` + `deployment.macos-dmg` (environment `release`).
  3. Swift Package (SwiftPM library): `integration.swift-package` + `deployment.swift-package`.
  4. Cloudflare Workers (Hono / Vite / Vinext): `integration.cloudflare-workers` + `deployment.cloudflare-workers` (environments `staging` / `production`).
  5. TypeScript / Bun service → Docker (GHCR): `integration.ts-bun` + `deployment.ts-docker`.
  6. TypeScript / Bun library (`@qtmleap/*` on GitHub Packages): `integration.ts-bun` + `deployment.ts-package`.
  7. Rust binary / CLI: `integration.rust` + `deployment.rust-release`.
  8. Rust service → Docker: `integration.rust` + `deployment.rust-docker`.
  9. Python (uv) service → Docker: `integration.python` + `deployment.python-docker`.
  10. Python (uv) package: `integration.python` + `deployment.python-package`.
  11. Go binary / service: `integration.go` + `deployment.go`.
  12. Terraform / infrastructure: `integration.terraform` + `deployment.terraform` (manual `plan` → `apply` only, never auto-apply on merge).
- **5 mandatory CI gates in `integration.yaml`**: every repository's CI must run (1) **linter**, (2) **formatter check**, (3) **400-line max file length check** (also adopt `qtmleap/biome-plugins` for TS/Biome, `qtmleap/rust-lints` for Rust, and SwiftLint `file_length: 400` for Swift), (4) **automated tests**, and (5) **commit message linting** (`commitlint` using the repo's `.commitlintrc.yaml` or `qtmleap`'s canonical 12-type / 128-char rules from `commitlintrc.template.yaml`). The templates already implement all five; see the templates `README.md`.
- **Mandatory workflow safety invariants**:
  - Integration: `permissions: { contents: read }` and `concurrency: { group: "${{ github.workflow }}-${{ github.event_name }}-${{ github.head_ref || github.ref }}", cancel-in-progress: true }`.
  - Deployment: `cancel-in-progress: false` always; grant extra scopes per job and repeat `contents: read` whenever job-level `permissions:` is overridden.
  - **Keep GitHub Actions up to date (including the templates)**: Whenever creating or updating `integration.yaml` / `deployment.yaml`, check the latest upstream releases of every `uses:` action (e.g., via `gh api repos/<owner>/<repo>/releases/latest --jq .tag_name`, and resolve the commit SHA for SHA-pinned actions like `actions/create-github-app-token`). If any action's major version (or pinned SHA) is outdated, bump it in **both** the target repository's workflows **and** all matching templates under `~/.gemini/config/templates/workflows/` (plus its `README.md` and these global rule files) so future repositories inherit the latest versions automatically.
  - Current baseline action versions (`actions/checkout@v7`, `actions/cache@v6`, `actions/upload-artifact@v7`, `actions/download-artifact@v8`, SHA-pinned `actions/create-github-app-token@acaece7d8da19e4b5d04e168913c70a76932682e # v3.5.0`, `actions/setup-go@v7`, `oven-sh/setup-bun@v2`, `cloudflare/wrangler-action@v4`, `docker/*` v4/v6/v7, `astral-sh/setup-uv@v10`, `Swatinem/rust-cache@v2`, `hashicorp/setup-terraform@v4`, `aws-actions/configure-aws-credentials@v6`, `softprops/action-gh-release@v3`).
  - Commitlint is installed isolated in `$RUNNER_TEMP/commitlint` (never in the repo root; avoids 401 on private `@qtmleap/*`), validating PRs with `--from <base.sha> --to <head.sha>` (`fetch-depth: 0`) and pushes with `--last`.
  - Private `qtmleap/QuantumLeap` SwiftPM auth: short-lived GitHub App token (fallback `secrets.QUANTUMLEAP_READ_TOKEN`) injected job-scoped via `GIT_CONFIG_COUNT` / `GIT_CONFIG_KEY_n` / `GIT_CONFIG_VALUE_n` extraheader — **never `git config --global`**; check out with `persist-credentials: false`.
  - Set `GH_TOKEN: ${{ github.token }}` explicitly on every `gh` CLI step (self-hosted runners strip the ambient token).
  - Runners: `ubuntu-latest` / `macos-15` by default; `qtmleap` repos may use `[self-hosted, ubuntu-latest, docker]` (4 GB RAM → cap heaps, e.g. `NODE_OPTIONS=--max-old-space-size=3072`) and `[self-hosted, macos-latest]`. Fork PRs must never run on self-hosted runners (`head.repo.full_name == github.repository` guard).
  - Jobs with `services:` (e.g. Postgres) must resolve the service host from `DOCKER_HOST` (DinD) with `127.0.0.1` fallback so they work on both GitHub-hosted and self-hosted runners.
  - Secrets hygiene: fail-fast validation of required secrets, `::add-mask::` for derived credentials, temporary keychains / key files (`chmod 600`, under `$RUNNER_TEMP`) cleaned up in `if: always()` steps; never mutate persistent runner state (`~/.gitconfig`, default keychain, `~/.npmrc` without restore).
