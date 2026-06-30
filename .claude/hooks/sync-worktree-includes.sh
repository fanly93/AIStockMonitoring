#!/usr/bin/env bash
# SessionStart hook: in a worktree, copy files listed in the main repo's
# .worktreeinclude (e.g. .env, .credentials.yaml) into this worktree.
# No-op in the main checkout. Best-effort: never blocks session start.
set -uo pipefail

new_wt="${CLAUDE_PROJECT_DIR:-$PWD}"

git_dir="$(git -C "$new_wt" rev-parse --git-dir 2>/dev/null || true)"
git_common="$(git -C "$new_wt" rev-parse --git-common-dir 2>/dev/null || true)"
# Not a git repo, or this IS the main checkout (git-dir == git-common-dir) -> nothing to do.
[ -n "$git_dir" ] && [ -n "$git_common" ] && [ "$git_dir" != "$git_common" ] || exit 0

# Main repo root = parent of the shared .git common dir (handles relative paths).
main_repo="$(cd "$new_wt" && cd "$git_common/.." && pwd 2>/dev/null)" || exit 0
include_file="$main_repo/.worktreeinclude"
[ -f "$include_file" ] || exit 0

while IFS= read -r relpath || [ -n "$relpath" ]; do
  case "$relpath" in ''|\#*) continue ;; esac
  src="$main_repo/$relpath"
  dst="$new_wt/$relpath"
  if [ -f "$src" ] && [ ! -e "$dst" ]; then
    mkdir -p "$(dirname "$dst")" && cp -p "$src" "$dst" 2>/dev/null || true
  fi
done < "$include_file"

exit 0
