<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/hero-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/readme/hero-light.svg">
    <img src="./assets/readme/hero-light.svg" width="100%" alt="failure-tracker: SQLite ledger and CLI for recurring workflow, skill, and tool failures">
  </picture>
</p>

<p align="center"><strong>English</strong> · <a href="./README.ko.md">한국어</a></p>

`failure-tracker` is a SQLite ledger and CLI for tracking recurring workflow, skill, hook, and tool failures. It deduplicates repeated errors into patterns so parallel agents can claim, attempt, and resolve root causes without duplicating work.

## How it works

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/how-it-works-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/readme/how-it-works-light.svg">
    <img src="./assets/readme/how-it-works-light.svg" width="100%" alt="failure-tracker workflow showing CLI entry, SHA-256 fingerprint deduplication, lease claiming, retry cap guards, resolution, and read-only doctor checks">
  </picture>
</p>

Every `record` call hashes the normalized `(repo, ref, kind, key)` tuple with SHA-256, updates the matching row in `failure_patterns`, and appends raw evidence to `failure_occurrences`. Workers acquire expiring leases inside `BEGIN IMMEDIATE` SQLite WAL transactions via `claim`, record outcomes via `attempt`, and close patterns via `resolve`. Recurring `fixed_unverified` or `verified` failures automatically reopen to `open`, failed attempts stop new claims once they hit `max_failed_attempts`, and `doctor` checks schema, integrity, and journal mode in read-only mode.

## Quickstart

Requires Python 3.11+, [uv](https://docs.astral.sh/uv/), and optionally `just`.

```bash
just sync
failure-tracker doctor --json
just --choose
```

`just sync` runs `uv tool install --reinstall .` and smoke-checks `--help` and `--version`. You can also install directly with `uv tool install --reinstall .`.

## Design

- **Deduplicated patterns (`failure_patterns`).** Failures sharing the same SHA-256 fingerprint over normalized `(target_repo, target_ref, failure_kind, key)` increment `occurrence_count` instead of creating duplicate work items.
- **Append-only occurrences (`failure_occurrences`).** Every `record` call appends timestamp, actor, workdir, command, exit code, symptom, and optional JSON context.
- **Improvement attempts (`improvement_attempts`).** Logs worker attempts and stops `claim` from leasing a pattern once failed attempts reach `--max-failed-attempts` (default `2`).
- **Automatic reopen.** If a `fixed_unverified` or `verified` pattern recurs, `record` resets it to `open` and clears any stale claim lease.
- **Lease-based parallel claiming.** `claim` acquires an expiring lease (default `--ttl 30m`) inside a `BEGIN IMMEDIATE` transaction over SQLite WAL mode.

## Usage and options

Common workflow commands:

```bash
# Record a failure occurrence
failure-tracker record \
  --repo my-skills \
  --ref skills/example/SKILL.md \
  --kind skill_gap \
  --title "Missing preflight check" \
  --symptom "Command failed when config file was absent" \
  --json

# List actionable patterns (open, claimed, fixed_unverified)
failure-tracker list --min-count 2 --json

# Claim the highest-priority open or expired-lease pattern for a repo
failure-tracker claim --repo my-skills --actor worker-1 --ttl 30m --json

# Record a failed or blocked attempt (releases the claim back to open)
failure-tracker attempt 1 --outcome failed --actor worker-1 --note "Patch broke unit tests" --json

# Resolve a pattern with fix layer, commit, and verification command
failure-tracker resolve 1 --fix-layer code_or_check --commit abc1234 --verify "just check" --actor worker-1 --json

# Read-only health check and active database path
failure-tracker doctor --json
failure-tracker path
```

Key configuration and allowed values:

| Item | Values / default |
|---|---|
| Database path | `--database PATH`, `$FAILURE_TRACKER_DB`, `$XDG_DATA_HOME/failure-tracker/failures.db`, or `~/.local/share/failure-tracker/failures.db` |
| Actor identity | `--actor NAME`, `$FAILURE_TRACKER_ACTOR`, `$USER`, or `unknown` |
| `--kind` | `tool_bug`, `rule_drift`, `skill_gap`, `hook_failure`, `env_drift`, `agent_mistake` |
| `--status` | `open`, `claimed`, `fixed_unverified`, `verified`, `wontfix`, `duplicate` |
| `--severity` | `high`, `normal`, `low` |
| `--fix-layer` | `code_or_check`, `delete_or_fix_doc`, `add_doc`, `wontfix` |
| `--outcome` | `succeeded`, `failed`, `blocked`, `abandoned` |

The `justfile` provides grouped inspection recipes for `just --choose`, including `just open`, `just recurring`, `just high`, `just unverified`, `just claimed`, `just all`, `just browse` (interactive `fzf` picker), `just doctor`, and `just path`.

## Development and license

Run the test suite and CLI smoke checks:

```bash
just check
just test
just sync
```

The README diagram source lives at `assets/readme/source/how-it-works.json` and renders to `assets/readme/how-it-works-light.svg` and `assets/readme/how-it-works-dark.svg` via Archify.

No `LICENSE` file or license metadata is currently present in this repository.
