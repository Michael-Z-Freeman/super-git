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

FAVORITES_FILE=".git/.super-git-favorites"
touch "${FAVORITES_FILE}"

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
git commit -m	Create a commit with a typed message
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

is_favorite() {
  local cmd="$1"
  grep -Fxq -- "${cmd}" "${FAVORITES_FILE}"
}

toggle_favorite() {
  local cmd="$1"
  local tmp
  tmp="$(mktemp)"

  if is_favorite "${cmd}"; then
    grep -Fxv -- "${cmd}" "${FAVORITES_FILE}" >"${tmp}" || true
  else
    cat "${FAVORITES_FILE}" >"${tmp}"
    printf '%s\n' "${cmd}" >>"${tmp}"
  fi

  mv "${tmp}" "${FAVORITES_FILE}"
}

sorted_menu_items() {
  local cmd description
  local favorite_lines=''
  local regular_lines=''

  while IFS=$'\t' read -r cmd description; do
    if [[ "${cmd}" == "__EXIT__" ]]; then
      continue
    fi

    if is_favorite "${cmd}"; then
      favorite_lines+="${cmd}"$'\t'"${description}"$'\n'
    else
      regular_lines+="${cmd}"$'\t'"${description}"$'\n'
    fi
  done < <(menu_items)

  printf '%s' "${favorite_lines}"
  printf '%s' "${regular_lines}"
  printf '%s\t%s\n' "__EXIT__" "Exit menu"
}

formatted_menu_items() {
  sorted_menu_items | awk -F '\t' -v favorites_file="${FAVORITES_FILE}" '
    BEGIN { OFS = "\t" }
    BEGIN {
      while ((getline line < favorites_file) > 0) {
        favorite[line] = 1
      }
      close(favorites_file)
    }
    {
      display_cmd = (favorite[$1] ? "♥ " : "  ") $1
      row_cmd[NR] = $1
      row_desc[NR] = $2
      row_display[NR] = display_cmd
      if (length(display_cmd) > max_cmd_len) {
        max_cmd_len = length(display_cmd)
      }
    }
    END {
      cmd_col_width = max_cmd_len + 8
      if (cmd_col_width < 44) {
        cmd_col_width = 44
      }
      for (i = 1; i <= NR; i++) {
        printf "%s\t%s\t%-*s%s\n", row_cmd[i], row_desc[i], cmd_col_width, row_display[i], row_desc[i]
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

run_selected_command() {
  local cmd="$1"
  local status=0
  local commit_message=""

  if [[ "${cmd}" == "git commit -m" ]]; then
    read -r -p "Commit message: " commit_message
    if [[ -z "${commit_message// }" ]]; then
      printf 'Commit cancelled: message is required.\n'
      return 0
    fi
    set +e
    git commit -m "${commit_message}"
    status=$?
    set -e
    return "${status}"
  fi

  set +e
  eval "${cmd}"
  status=$?
  set -e

  return "${status}"
}

menu_position_for_cmd() {
  local selected_cmd="$1"

  formatted_menu_items | awk -F '\t' -v cmd="${selected_cmd}" '
    $1 == cmd {
      print NR
      exit
    }
  '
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
      --expect='ctrl-f' \
      --bind="load:pos(${menu_pos})" \
      --prompt='Search: ' \
      --header="${header}" \
      --info='inline-right:Ctrl-F toggle favorite'
  )"

  [[ -z "${selection}" ]] && exit 0

  pressed_key="$(printf '%s\n' "${selection}" | sed -n '1p')"
  selected_line="$(printf '%s\n' "${selection}" | sed -n '2p')"
  [[ -z "${selected_line}" ]] && exit 0

  cmd="$(printf '%s\n' "${selected_line}" | cut -f1)"
  description="$(printf '%s\n' "${selected_line}" | cut -f2)"

  if [[ "${cmd}" == "__EXIT__" ]]; then
    exit 0
  fi

  if [[ "${pressed_key}" == "ctrl-f" ]]; then
    toggle_favorite "${cmd}"
    menu_pos="$(menu_position_for_cmd "${cmd}")"
    : "${menu_pos:=1}"
    continue
  fi

  menu_pos="$(menu_position_for_cmd "${cmd}")"
  : "${menu_pos:=1}"

  clear
  printf 'Command : %s\n' "${cmd}"
  printf 'Info    : %s\n\n' "${description}"

  echo
  if ! run_selected_command "${cmd}"; then
    printf 'Command exited with non-zero status.\n'
  fi
  echo

  read -r -p "Press Enter to return to the menu..."
done
