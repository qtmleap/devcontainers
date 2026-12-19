# Global agent rules (backup)

日本語: 個人用のグローバル・エージェントルール（Claude Code / Codex / Gemini）と、ルールが参照する linter・CI テンプレートのバックアップです。ブートストラップでは配布されません。

## Purpose

A version-controlled backup of my personal global agent rules and the
linter / CI templates those rules reference:

| File in this repo | Live location on the host | Used by |
| --- | --- | --- |
| `CLAUDE.md` | `~/.claude/CLAUDE.md` | Claude Code |
| `CLAUDE.md` | `~/.codex/AGENTS.md` | Codex |
| `CLAUDE.md` | `~/.gemini/config/GEMINI.md` | Gemini / Antigravity |
| `templates/configs/` | `~/.gemini/config/templates/configs/` | linter / formatter / commitlint configs |
| `templates/workflows/` | `~/.gemini/config/templates/workflows/` | `integration.yaml` / `deployment.yaml` templates |

All three rule files carry the same text, so a single `CLAUDE.md` is stored here.

## Restore / install

These commands **overwrite** the existing files. Compare first, e.g.
`diff docs/global-agent-rules/CLAUDE.md ~/.claude/CLAUDE.md` and
`diff -r docs/global-agent-rules/templates ~/.gemini/config/templates`.

```sh
mkdir -p ~/.claude ~/.codex ~/.gemini/config
cp docs/global-agent-rules/CLAUDE.md ~/.claude/CLAUDE.md
cp docs/global-agent-rules/CLAUDE.md ~/.codex/AGENTS.md
cp docs/global-agent-rules/CLAUDE.md ~/.gemini/config/GEMINI.md
cp -a docs/global-agent-rules/templates ~/.gemini/config/
```

The rules refer to the templates as `~/.gemini/config/templates/{configs,workflows}/`,
so keep that layout.

## Snapshot, not a sync

- Snapshot date: 2026-12-20.
- `CLAUDE.md` sha256: `6e71b07d82522d703b0b7fdd5d90aed03aab2e1499f3b8eea33acb2cfa6b6b97`
  (recompute with `shasum -a 256 docs/global-agent-rules/CLAUDE.md`).
- Nothing syncs automatically. Either edit the copy in this repo and `cp` it
  outward, or copy the live file back in and review the diff before committing.
- `CLAUDE.md` differs from the live file only in that the absolute home path was
  replaced with `~`. Never commit host-specific paths, usernames or secrets;
  the templates only name GitHub secrets (e.g. `secrets.APPLE_TEAM_ID`), never values.

## Scope

This directory is documentation / backup only. The bootstrap procedure in the
root `README.md` does **not** copy it into downstream projects, so it does not
affect the files that procedure installs.
