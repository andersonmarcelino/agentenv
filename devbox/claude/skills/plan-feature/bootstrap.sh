#!/usr/bin/env bash
# plan-feature driver: dumps the context needed to plan a feature.
#
# Usage:
#   bash ~/.claude/skills/plan-feature/bootstrap.sh              # newest file in plan_features/
#   bash ~/.claude/skills/plan-feature/bootstrap.sh my_feature.md
#
# For the feature file it prints the text; for each repo it touches it prints the
# AI-instructions file, branch, work in progress (git diff main) and the test/lint
# commands it can detect. Read-only: it never changes anything.
set -uo pipefail

WS="${WORKSPACE:-/workspace}"
PF="$WS/plan_features"
MAX_DIFF_LINES="${MAX_DIFF_LINES:-400}"

hr() { printf '\n%s\n%s\n' "================================================================" "$*"; }

[ -d "$PF" ] || { echo "plan_features/ does not exist: create $PF and drop a feature file in it"; exit 1; }

if [ -n "${1:-}" ]; then
  feature="$PF/${1#plan_features/}"
else
  feature=$(find "$PF" -maxdepth 1 -type f ! -name '.*' -printf '%T@ %p\n' | sort -nr | head -1 | cut -d' ' -f2-)
fi
[ -n "$feature" ] && [ -f "$feature" ] || { echo "plan_features/ is empty (or file not found): drop a feature description file in it first"; exit 1; }

hr "FEATURE FILE: $feature"
cat "$feature"
if grep -q '^#\+ *AI PLANNING' "$feature"; then
  echo; echo "!! This file already has an AI PLANNING section. Update it instead of appending a second one."
fi

# Known repos: git repositories directly under the workspace
mapfile -t known < <(find "$WS" -mindepth 2 -maxdepth 2 -name .git -printf '%h\n' | xargs -rn1 basename | sort)

# Detection: "Repositories: a and b" / "Repository: a, b" line + repo names mentioned in the text
declare -A hit=()
line=$(grep -iE '^ *repositor(y|ies) *:' "$feature" | head -1 | cut -d: -f2-)
for w in $(printf '%s' "$line" | tr ',/' '  ' | sed 's/ and / /g'); do
  [ -d "$WS/$w/.git" ] && hit[$w]=1
done
for r in "${known[@]}"; do
  grep -qwF -- "$r" "$feature" && hit[$r]=1
done

hr "KNOWN REPOS IN $WS"
printf '  %s\n' "${known[@]:-(none)}"

if [ "${#hit[@]}" -eq 0 ]; then
  hr "REPOS: NONE auto-detected"
  echo "Add a line like 'Repositories: <a> and <b>' to the feature file, or pick from the list above."
  echo "If the feature needs a new repo, plan its creation as the first step."
  exit 0
fi

for r in $(printf '%s\n' "${!hit[@]}" | sort); do
  dir="$WS/$r"
  hr "REPO: $r ($dir)"

  ai=""
  [ -f "$dir/AGENTS.md" ] && ai="$dir/AGENTS.md"
  [ -z "$ai" ] && [ -f "$dir/CLAUDE.md" ] && ai="$dir/CLAUDE.md"
  if [ -n "$ai" ]; then
    echo "--- AI instructions: ${ai#$WS/}"
    cat "$ai"
  else
    echo "--- AI instructions: NONE (the plan's first step for this repo should add a CLAUDE.md)"
  fi

  echo
  echo "--- branch: $(git -C "$dir" branch --show-current 2>/dev/null)"
  echo "--- status:"
  git -C "$dir" status --short 2>/dev/null | head -50
  base=main
  git -C "$dir" rev-parse --verify -q "$base" >/dev/null || base=$(git -C "$dir" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
  if [ -n "$base" ] && git -C "$dir" rev-parse --verify -q "$base" >/dev/null; then
    echo "--- git diff $base --stat (work in progress):"
    git -C "$dir" diff "$base" --stat 2>/dev/null | tail -30
    total=$(git -C "$dir" diff "$base" 2>/dev/null | wc -l)
    if [ "$total" -gt 0 ]; then
      echo "--- git diff $base (first $MAX_DIFF_LINES of $total lines):"
      git -C "$dir" diff "$base" 2>/dev/null | head -n "$MAX_DIFF_LINES"
    fi
  else
    echo "--- no main branch yet (new repo?)"
  fi

  echo
  echo "--- test/lint commands:"
  found=0
  if [ -f "$dir/Makefile" ]; then
    for t in test lint; do
      if grep -qE "^$t:" "$dir/Makefile"; then echo "  make $t   (Makefile target)"; found=1; fi
    done
  fi
  if [ -n "$ai" ]; then
    grep -nE '(make (test|lint)|docker( compose)? (run|exec).*(test|spec|lint|vitest|jest|pytest|rspec|rubocop|eslint))' "$ai" \
      | sed 's/^/  from AI file, line /' && found=1
  fi
  [ "$found" -eq 0 ] && echo "  NOT FOUND: derive them from the repo (compose.yaml, package.json, Dockerfile) and plan a step that adds 'make test' / 'make lint'"
done
