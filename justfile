cli := "uv run failure-tracker"

# Show available commands.
[private]
default:
    @just --list

alias install := sync

# Show open failure patterns that still need work.
[group('inspect')]
open *args:
    {{cli}} list --status open {{args}}

# Show actionable failure patterns (open, claimed, fixed_unverified).
[group('inspect')]
list *args:
    {{cli}} list {{args}}

# Show open patterns that recurred at least twice.
[group('inspect')]
recurring *args:
    {{cli}} list --status open --min-count 2 {{args}}

# Show high-severity open failure patterns.
[group('inspect')]
high *args:
    {{cli}} list --status open --severity high {{args}}

# Show fixed patterns waiting for verification.
[group('inspect')]
unverified *args:
    {{cli}} list --status fixed_unverified {{args}}

# Show patterns currently leased by workers.
[group('inspect')]
claimed *args:
    {{cli}} list --status claimed {{args}}

# Show all failure patterns including verified, wontfix, and duplicate.
[group('inspect')]
all *args:
    {{cli}} list --all {{args}}

# Pick a failure pattern interactively with fzf and show full details.
[group('inspect')]
browse *args:
    #!/usr/bin/env bash
    set -euo pipefail
    selected="$({{cli}} list --all {{args}} | fzf --height 80% --reverse --preview 'id=$(printf "%s" {1} | sed -nE "s/^#([0-9]+)$/\1/p"); [ -n "$id" ] && {{cli}} show "$id" || true' --preview-window 'down:60%:wrap' || true)"
    id="$(printf '%s\n' "$selected" | sed -nE 's/^#([0-9]+).*/\1/p')"
    if [ -n "$id" ]; then exec {{cli}} show "$id"; fi

# Check database, schema, integrity, and actor without writing.
[group('inspect')]
doctor *args:
    {{cli}} doctor {{args}}

# Print the active SQLite database path.
[group('inspect')]
path *args:
    {{cli}} path {{args}}

# Run tests and smoke-check the CLI entrypoint.
[group('dev')]
check: test
    {{cli}} --help >/dev/null
    {{cli}} --version >/dev/null

# Run behavior tests.
[group('dev')]
test *args:
    uv run python -m unittest discover -s tests -v {{args}}

# Execute failure-tracker once with arbitrary arguments.
[group('dev')]
run *args:
    {{cli}} {{args}}

# Install or refresh failure-tracker on user PATH.
[group('setup')]
sync:
    #!/usr/bin/env bash
    set -euo pipefail
    uv tool install --reinstall .
    failure-tracker --help >/dev/null
    failure-tracker --version >/dev/null
