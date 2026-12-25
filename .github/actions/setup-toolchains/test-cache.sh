#!/usr/bin/env bash
set -euo pipefail
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export RUNNER_TOOL_CACHE="$tmp/tools"
start() {
  export HOME="$tmp/runner-$1" GITHUB_REPOSITORY_ID="$2" GITHUB_EVENT_NAME="$3" GITHUB_REF="$4"
  rm -rf "$HOME/work"
  bash -eo pipefail "$(dirname "$0")/job-started.sh"
}

start 1 42 pull_request refs/pull/7/merge
for path in uv bun deno/npm; do
  touch "$HOME/work/_cache/$path/package"
done
touch "$HOME/work/_cache/deno/history"
start 1 42 push refs/heads/main
[[ ! -e "$HOME/work/_cache/uv/package" ]]
start 2 42 pull_request refs/pull/7/merge
for path in uv bun deno/npm; do
  [[ -f "$HOME/work/_cache/$path/package" ]]
done
[[ ! -e "$HOME/work/_cache/deno/history" ]]
start 2 43 pull_request refs/pull/7/merge
[[ ! -e "$HOME/work/_cache/bun/package" ]]
start 2 42 pull_request refs/pull/8/merge
[[ ! -e "$HOME/work/_cache/bun/package" ]]
start 2 42 pull_request_target refs/heads/main
[[ ! -e "$HOME/work/_cache" ]]
start 2 42 pull_request refs/pull/../../merge
[[ ! -e "$HOME/work/_cache" ]]

# Two slots can switch PRs at once. Keep a live reader, then reclaim after the last leaves.
start 1 42 pull_request refs/pull/7/merge
start 2 42 pull_request refs/pull/7/merge
start 1 42 pull_request refs/pull/8/merge
[[ -f "$tmp/runner-2/work/_cache/uv/package" ]]
start 2 42 pull_request refs/pull/9/merge
[[ ! -e "$RUNNER_TOOL_CACHE/packages/42/pr-7" ]]
start 1 42 pull_request refs/pull/7/merge & a=$!
start 2 42 pull_request refs/pull/7/merge & b=$!
wait "$a"
wait "$b"
[[ "$tmp/runner-1/work/_cache/bun" -ef "$tmp/runner-2/work/_cache/bun" ]]
