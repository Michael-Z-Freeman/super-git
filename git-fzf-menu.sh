#!/usr/bin/env bash

set -euo pipefail

if ! command -v git >/dev/null 2>&1; then
  echo "Error: git is not installed or not in PATH." >&2
  exit 1
fi

if ! command -v fzf >/dev/null 2>&1; then
  echo "Error: fzf is not installed or not in PATH." >&2
  echo "Install on macOS with: brew install fzf" >&2
  exit 1
fi

if ! git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
  echo "Error: not inside a Git repository." >&2
  exit 1
fi

menu_items() {
  cat <<'EOF'
Status	git status	Show working tree status
Log (graph, last 20)	git log --oneline --graph --decorate -20	Show compact commit graph
Branches (verbose)	git branch -vv	List local branches with upstream info
Fetch + prune	git fetch --all --prune	Fetch remotes and prune deleted refs
Pull (rebase)	git pull --rebase	Pull latest changes using rebase
Push	git push	Push current branch
Diff (unstaged)	git diff	Show unstaged changes
Diff (staged)	git diff --staged	Show staged changes
Add all	git add -A	Stage all tracked/untracked changes
Commit	git commit	Open editor and create a commit
Amend (no edit)	git commit --amend --no-edit	Amend last commit without changing message
Stash push (-u)	git stash push -u	Stash tracked + untracked changes
Stash pop	git stash pop	Re-apply latest stash and drop it
Switch previous branch	git switch -	Switch to previously checked-out branch
Reflog (last 20)	git reflog -20	Show recent HEAD movements
Clean dry-run	git clean -nd	Preview untracked files/dirs to be removed
Unstage all	git restore --staged .	Unstage everything currently staged
Reset soft HEAD~1	git reset --soft HEAD~1	Undo last commit, keep changes staged
Exit	__EXIT__	Exit menu
EOF
}

while true; do
  selection="$(
    menu_items | fzf \
      --ansi \
      --height=70% \
      --layout=reverse \
      --border \
      --delimiter='\t' \
      --with-nth=1,3 \
      --prompt='git-menu> ' \
      --header=$'Use arrow keys or type to search. Press Enter to select.' \
      --preview-window='down,4,wrap' \
      --preview='echo "Command: {2}\n\nDescription: {3}"'
  )"

  [[ -z "${selection}" ]] && exit 0

  label="$(printf '%s\n' "${selection}" | cut -f1)"
  cmd="$(printf '%s\n' "${selection}" | cut -f2)"
  description="$(printf '%s\n' "${selection}" | cut -f3)"

  if [[ "${cmd}" == "__EXIT__" ]]; then
    exit 0
  fi

  clear
  printf 'Selected: %s\n' "${label}"
  printf 'Command : %s\n' "${cmd}"
  printf 'Info    : %s\n\n' "${description}"

  read -r -p "Run this command? [y/N]: " confirm
  if [[ "${confirm}" =~ ^[Yy]$ ]]; then
    echo
    eval "${cmd}"
    echo
  else
    echo "Skipped."
    echo
  fi

  read -r -p "Press Enter to return to the menu..."
done
