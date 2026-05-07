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
git status	Show working tree status
git log --oneline --graph --decorate -20	Show compact commit graph
git branch -vv	List local branches with upstream info
git fetch --all --prune	Fetch remotes and prune deleted refs
git pull --rebase	Pull latest changes using rebase
git push	Push current branch
git diff	Show unstaged changes
git diff --staged	Show staged changes
git add -A	Stage all tracked/untracked changes
git commit	Open editor and create a commit
git commit --amend --no-edit	Amend last commit without changing message
git stash push -u	Stash tracked + untracked changes
git stash pop	Re-apply latest stash and drop it
git switch -	Switch to previously checked-out branch
git reflog -20	Show recent HEAD movements
git clean -nd	Preview untracked files/dirs to be removed
git restore --staged .	Unstage everything currently staged
git reset --soft HEAD~1	Undo last commit, keep changes staged
__EXIT__	Exit menu
EOF
}

formatted_menu_items() {
  menu_items | awk -F '\t' '
    BEGIN { OFS = "\t" }
    {
      row[NR] = $0
      if (length($1) > max_cmd_len) {
        max_cmd_len = length($1)
      }
    }
    END {
      cmd_col_width = max_cmd_len + 8
      if (cmd_col_width < 44) {
        cmd_col_width = 44
      }
      for (i = 1; i <= NR; i++) {
        split(row[i], fields, "\t")
        printf "%s\t%s\t%-*s%s\n", fields[1], fields[2], cmd_col_width, fields[1], fields[2]
      }
    }
  '
}

build_header() {
  local title="Super Git"
  local width=80
  local pad=0

  if command -v tput >/dev/null 2>&1; then
    width="$(tput cols 2>/dev/null || echo 80)"
  fi

  if [[ "${width}" =~ ^[0-9]+$ ]] && (( width > ${#title} )); then
    pad=$(( (width - ${#title}) / 2 ))
  fi

  printf '%*s%s\n' "${pad}" '' "${title}"
}

while true; do
  : "${menu_pos:=1}"
  header="$(build_header)"
  selection="$(
    formatted_menu_items | fzf \
      --ansi \
      --height=70% \
      --layout=reverse \
      --border \
      --header-first \
      --delimiter='\t' \
      --with-nth=3 \
      --bind="load:pos(${menu_pos})" \
      --prompt='Search: ' \
      --header="${header}"
  )"

  [[ -z "${selection}" ]] && exit 0

  cmd="$(printf '%s\n' "${selection}" | cut -f1)"
  description="$(printf '%s\n' "${selection}" | cut -f2)"

  if [[ "${cmd}" == "__EXIT__" ]]; then
    exit 0
  fi

  menu_pos="$(
    menu_items | awk -F '\t' -v selected_cmd="${cmd}" '
      $1 == selected_cmd {
        print NR
        exit
      }
    '
  )"
  : "${menu_pos:=1}"

  clear
  printf 'Command : %s\n' "${cmd}"
  printf 'Info    : %s\n\n' "${description}"

  echo
  eval "${cmd}"
  echo

  read -r -p "Press Enter to return to the menu..."
done
