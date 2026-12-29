<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/hero-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/readme/hero-light.svg">
    <img src="./assets/readme/hero-light.svg" width="100%" alt="failure-tracker: 반복되는 워크플로, 스킬, 도구 실패를 추적하는 SQLite 원장과 CLI">
  </picture>
</p>

<p align="center"><a href="./README.md">English</a> · <strong>한국어</strong></p>

`failure-tracker`는 반복되는 워크플로, 스킬, 훅, 도구 실패를 기록하는 SQLite 원장이자 CLI입니다. 같은 오류를 패턴 단위로 중복 제거해 병렬 에이전트가 작업을 겹치지 않고 원인을 찾아 고칠 수 있습니다.

## 동작 방식

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="./assets/readme/how-it-works-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="./assets/readme/how-it-works-light.svg">
    <img src="./assets/readme/how-it-works-light.svg" width="100%" alt="CLI 진입, SHA-256 지문 중복 제거, 리스 점유, 재시도 상한 가드, 해결 처리, 읽기 전용 doctor 점검을 보여주는 failure-tracker 동작 흐름">
  </picture>
</p>

`record`는 정규화한 `(repo, ref, kind, key)` 값을 SHA-256 지문으로 해시해 `failure_patterns`를 갱신하고, 원본 증적을 `failure_occurrences`에 추가합니다. 작업자는 SQLite WAL 모드와 `BEGIN IMMEDIATE` 트랜잭션 안에서 `claim`으로 만료 시간이 있는 리스를 얻고, `attempt`로 시도 결과를 남기며, `resolve`로 패턴을 닫습니다. `fixed_unverified`나 `verified` 상태였던 패턴이 다시 발생하면 자동으로 `open`으로 돌아가고, 실패 횟수가 `max_failed_attempts`에 도달한 패턴은 더 이상 점유되지 않습니다. `doctor`는 읽기 전용으로 스키마, 무결성, 저널 모드를 점검합니다.

## 빠른 시작

Python 3.11+와 [uv](https://docs.astral.sh/uv/)가 필요합니다. `just`가 있으면 레시피로 실행할 수 있습니다.

```bash
just sync
failure-tracker doctor --json
just --choose
```

`just sync`는 `uv tool install --reinstall .`를 실행한 뒤 `--help`와 `--version`을 확인합니다. `uv tool install --reinstall .`를 직접 실행해도 됩니다.

## 설계 원칙

- **패턴 중복 제거 (`failure_patterns`).** 정규화한 `(target_repo, target_ref, failure_kind, key)`의 SHA-256 지문이 같으면 새 항목을 만들지 않고 `occurrence_count`만 올립니다.
- **추가 전용 발생 이력 (`failure_occurrences`).** `record` 호출마다 시각, 작업자, 작업 디렉터리, 명령, 종료 코드, 증상, 선택적 JSON 컨텍스트를 덧붙입니다.
- **개선 시도 기록 (`improvement_attempts`).** 작업자의 시도 이력을 저장하고, 실패한 시도가 `--max-failed-attempts`(기본값 `2`)에 도달하면 `claim` 대상에서 제외합니다.
- **자동 재오픈.** `fixed_unverified` 또는 `verified` 패턴이 다시 발생하면 `record`가 상태를 `open`으로 되돌리고 기존 리스를 해제합니다.
- **리스 기반 병렬 점유.** `claim`은 SQLite WAL 모드의 `BEGIN IMMEDIATE` 트랜잭션 안에서 만료 시간이 있는 리스(기본값 `--ttl 30m`)를 잡습니다.

## 사용법과 옵션

자주 쓰는 워크플로 명령입니다.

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

주요 설정과 허용 값입니다.

| 항목 | 값 / 기본값 |
|---|---|
| 데이터베이스 경로 | `--database PATH`, `$FAILURE_TRACKER_DB`, `$XDG_DATA_HOME/failure-tracker/failures.db`, 또는 `~/.local/share/failure-tracker/failures.db` |
| 작업자 식별자 | `--actor NAME`, `$FAILURE_TRACKER_ACTOR`, `$USER`, 또는 `unknown` |
| `--kind` | `tool_bug`, `rule_drift`, `skill_gap`, `hook_failure`, `env_drift`, `agent_mistake` |
| `--status` | `open`, `claimed`, `fixed_unverified`, `verified`, `wontfix`, `duplicate` |
| `--severity` | `high`, `normal`, `low` |
| `--fix-layer` | `code_or_check`, `delete_or_fix_doc`, `add_doc`, `wontfix` |
| `--outcome` | `succeeded`, `failed`, `blocked`, `abandoned` |

`justfile`에는 `just --choose`로 고를 수 있는 조회 레시피(`just open`, `just recurring`, `just high`, `just unverified`, `just claimed`, `just all`, `fzf` 기반 `just browse`, `just doctor`, `just path`)가 들어 있습니다.

## 개발과 라이선스

테스트와 CLI 동작 점검을 실행합니다.

```bash
just check
just test
just sync
```

README 다이어그램 소스는 `assets/readme/source/how-it-works.json`이며, Archify로 `assets/readme/how-it-works-light.svg`와 `assets/readme/how-it-works-dark.svg`를 생성합니다.

현재 이 저장소에는 별도 `LICENSE` 파일이나 라이선스 메타데이터가 없습니다.
