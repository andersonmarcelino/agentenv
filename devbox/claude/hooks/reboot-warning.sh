#!/usr/bin/env bash
# PostToolUse hook: warn the agent before the daily devbox restart.
#
# The devbox restarts every day at 06:00 (AGENTENV_RESTART_AT). From
# AGENTENV_WARN_MINUTES before that, the first tool call of a session with an
# open task gets an instruction to save its work and write
# /workspace/.agent/RESUME, and to schedule a reminder in this same session for
# after the restart. Remote Control restores the session by itself after the
# restart; the reminder is what makes it carry on.
set -u

DIR="${AGENTENV_TASK_DIR:-/workspace/.agent}"
# optional overrides, e.g. to test with a restart a few minutes from now:
# AGENTENV_RESTART_AT=09:45 AGENTENV_WARN_MINUTES=3 AGENTENV_RESUME_AT=09:48
# shellcheck disable=SC1091
[ -f "$DIR/restart.env" ] && . "$DIR/restart.env"
RESTART_AT="${AGENTENV_RESTART_AT:-06:00}"
WARN_MINUTES="${AGENTENV_WARN_MINUTES:-20}"
RESUME_AT="${AGENTENV_RESUME_AT:-$(date -d "today $RESTART_AT 20 minutes" +%H:%M)}"

cat >/dev/null
[ -f "$DIR/TASK_OPEN" ] || exit 0
[ -f "$DIR/RESUME" ] && exit 0

now=$(date +%s)
restart=$(date -d "today $RESTART_AT" +%s) || exit 0
[ "$now" -ge $((restart - WARN_MINUTES * 60)) ] && [ "$now" -lt "$restart" ] || exit 0

flag="$DIR/restart-warned-$(date +%F)"
[ -f "$flag" ] && exit 0
touch "$flag"

msg="The devbox restarts at $RESTART_AT, in less than $WARN_MINUTES minutes, and every running process dies with it. Save your work now, before anything else: 1) let the current command finish, but start nothing long (no full test suite, build or render); 2) commit what is in progress, even if red, as 'wip: <step>' on the feature branch and push it; 3) write /workspace/.agent/RESUME with the feature file path, the repos and branches, the plan step you are on, exactly what is done and what is not, and the next command to run. 4) schedule a reminder in this same session for $RESUME_AT (the scheduling tool you have for reminders/wakeups, not a new session) saying: read /workspace/.agent/RESUME, delete it and continue the task to the end. Keep /workspace/.agent/TASK_OPEN. Then you may end your turn: Remote Control brings this session back after the restart and the reminder wakes you up."
jq -n --arg m "$msg" '{hookSpecificOutput: {hookEventName: "PostToolUse", additionalContext: $m}}'
