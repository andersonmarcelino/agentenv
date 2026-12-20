#!/usr/bin/env bash
# Stop hook: do not let the agent end its turn while a task is open.
#
# The agent creates /workspace/.agent/TASK_OPEN when it starts a task and
# deletes it only when everything in the task's "Done when" is finished. While
# that file exists, every attempt to stop is blocked and the agent is told to
# keep going. The only way out is /workspace/.agent/BLOCKED, written when the
# task truly depends on something only Anderson can fix.
#
# The first session that tries to stop after TASK_OPEN appears becomes its
# owner, so ordinary conversations in other Remote Control sessions are not
# affected.
#
# /workspace/.agent/RESUME (work saved for the daily restart) also lets the
# turn end.
set -u

DIR="${AGENTENV_TASK_DIR:-/workspace/.agent}"
OPEN="$DIR/TASK_OPEN"
BLOCKED="$DIR/BLOCKED"
OWNER="$DIR/owner"
COUNT="$DIR/stops"
MAX_BLOCKS="${AGENTENV_MAX_BLOCKS:-200}"

input=$(cat)
session=$(printf '%s' "$input" | jq -r '.session_id // empty' 2>/dev/null)

if [ ! -f "$OPEN" ]; then
  # no open task: clean leftovers and let the turn end normally
  rm -f "$OWNER" "$COUNT" "$BLOCKED" "$DIR/RESUME" "$DIR"/restart-warned-*
  exit 0
fi
[ -f "$BLOCKED" ] && exit 0
# work saved for the daily restart (see reboot-warning.sh): may stop
[ -f "$DIR/RESUME" ] && exit 0

if [ -s "$OWNER" ]; then
  [ "$(cat "$OWNER")" = "$session" ] || exit 0
elif [ -n "$session" ]; then
  printf '%s' "$session" >"$OWNER"
fi

# safety net against an endless loop
n=$(( $(cat "$COUNT" 2>/dev/null || echo 0) + 1 ))
printf '%s' "$n" >"$COUNT"
[ "$n" -gt "$MAX_BLOCKS" ] && exit 0

task=$(head -c 300 "$OPEN" | tr -d '\r')
reason="DO NOT STOP. The task is not finished (/workspace/.agent/TASK_OPEN exists${task:+: $task}). Anderson is not here and will not answer: do not ask whether to continue, do not announce the next step, run it now. Go on to the next unfinished item of the task. Delete /workspace/.agent/TASK_OPEN only when everything is done and reported. If you are truly stuck on something only Anderson can fix (missing access, credential, service down), first do everything that does not depend on it, then write the reason to /workspace/.agent/BLOCKED."
jq -n --arg r "$reason" '{decision: "block", reason: $r}'
