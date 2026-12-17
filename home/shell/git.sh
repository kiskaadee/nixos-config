# shellcheck shell=bash
# 🌟 Custom Git Automation & Helper Utilities
# Sourced in .bashrc to streamline gitignore modifications, commit-push workflows, and new repo setups.

# 1. gitignore: Quickly appends patterns to the repository's root .gitignore file.
gitignore() {
    if [ $# -eq 0 ]; then
        echo "Usage: gitignore <pattern> [pattern...]"
        return 1
    fi

    # Find the top-level repository directory path
    local GIT_ROOT
    GIT_ROOT=$(git rev-parse --show-toplevel 2> /dev/null)
    if [ -z "$GIT_ROOT" ]; then
        echo "Error: Not a Git repository."
        return 1
    fi

    local GIT_IGNORE_FILE="$GIT_ROOT/.gitignore"

    if [ ! -f "$GIT_IGNORE_FILE" ]; then
        touch "$GIT_IGNORE_FILE"
    fi

    # Ensure the gitignore file ends with a trailing newline if it has content
    if [ -s "$GIT_IGNORE_FILE" ] && [ "$(tail -c1 "$GIT_IGNORE_FILE" | wc -l)" -eq 0 ]; then
        echo "" >> "$GIT_IGNORE_FILE"
    fi

    local added_count=0

    for pattern in "$@"; do
        # Check if the pattern is already present in the .gitignore file
        if rg -Fxq "$pattern" "$GIT_IGNORE_FILE"; then
            echo "Skipping '$pattern' (already in .gitignore)"
        else
            echo "$pattern" >> "$GIT_IGNORE_FILE"
            echo "Added '$pattern'"
            ((added_count++))
        fi
    done

    if [ "$added_count" -eq 0 ]; then
        echo "No new patterns were added."
    fi
}

# 2. gacp: Git Add, Commit, and Push shorthand
# Performs a global staging, commits with the specified message, and pushes to origin on the active branch.
gacp() {
    if [ -z "$1" ]; then
        echo "Usage: gacp <commit-message>"
        return 1
    fi
    git add -A 
    git commit -m "$1"
    local branch_name
    branch_name=$(git branch --show-current)
    git push origin "${branch_name}"   
    echo "Pushed to origin/${branch_name}"
}

# 3. _gwt_entries: Emits tab-separated "<label>\t<path>" lines for active, non-bare worktrees.
_gwt_entries() {
    local wt_path="" branch="" is_bare=0 line=""

    _gwt_emit_entry() {
        if [[ -n "$wt_path" && "$is_bare" -eq 0 && -d "$wt_path" ]]; then
            local label="${branch:-${wt_path##*/}}"
            printf '%s\t%s\n' "$label" "$wt_path"
        fi
    }

    while IFS= read -r line || [[ -n "$line" ]]; do
        case "$line" in
            "")
                _gwt_emit_entry
                wt_path=""
                branch=""
                is_bare=0
                ;;
            "worktree "*)
                wt_path="${line#worktree }"
                ;;
            "branch refs/heads/"*)
                branch="${line#branch refs/heads/}"
                ;;
            "branch "*)
                branch="${line#branch }"
                ;;
            "detached")
                branch=""
                ;;
            "bare")
                is_bare=1
                ;;
        esac
    done < <(git worktree list --porcelain 2>/dev/null)

    _gwt_emit_entry
    unset -f _gwt_emit_entry
}

# 4. gwt: Jump between Git worktrees by branch/basename, fuzzy query, or interactive fzf picker.
gwt() {
    case "${1:-}" in
        -h|--help)
            cat <<'EOF'
Usage: gwt [branch|query|-|@]
  <no args>  Interactive fzf worktree picker with status/log preview
  <query>    Jump by exact branch, unique folder basename, or fzf filter
  @          Jump to the primary (main) worktree
  -          Toggle back to the previous directory (cd -)
EOF
            return 0
            ;;
        -)
            cd - || return 1
            return 0
            ;;
    esac

    if ! git rev-parse --git-common-dir >/dev/null 2>&1; then
        echo "Error: Not a Git repository." >&2
        return 1
    fi

    local entries
    entries=$(_gwt_entries)
    if [[ -z "$entries" ]]; then
        echo "Error: No active worktrees found." >&2
        return 1
    fi

    local -a fzf_opts=(
        --delimiter=$'\t'
        "--with-nth=1,2"
        --height=40%
        --reverse
        --prompt="Worktree > "
        --preview='git -C {2} status -sb && echo && git -C {2} log -n 8 --oneline --decorate --color=always'
        --preview-window='right:50%:rounded'
    )

    local target="" selected="" rc=0

    if [[ $# -eq 0 ]]; then
        selected=$(printf '%s\n' "$entries" | fzf "${fzf_opts[@]}") || rc=$?
        [[ -z "$selected" ]] && return 0
        target="${selected#*$'\t'}"
    elif [[ "$1" == "@" ]]; then
        IFS=$'\t' read -r _ target <<< "$entries"
    else
        local query="$1" label wt_path
        while IFS=$'\t' read -r label wt_path; do
            if [[ "$label" == "$query" ]]; then
                target="$wt_path"
                break
            fi
        done <<< "$entries"

        if [[ -z "$target" ]]; then
            local -a base_matches=()
            while IFS=$'\t' read -r _ wt_path; do
                if [[ "${wt_path##*/}" == "$query" ]]; then
                    base_matches+=("$wt_path")
                fi
            done <<< "$entries"
            if [[ "${#base_matches[@]}" -eq 1 ]]; then
                target="${base_matches[0]}"
            fi
        fi

        if [[ -z "$target" ]]; then
            selected=$(printf '%s\n' "$entries" | fzf "${fzf_opts[@]}" --query="$query" --select-1 --exit-0) || rc=$?
            if [[ -z "$selected" ]]; then
                if [[ "$rc" -eq 130 ]]; then
                    return 0
                fi
                if [[ "$rc" -le 1 ]]; then
                    echo "Error: No worktree matching '$query'." >&2
                fi
                return 1
            fi
            target="${selected#*$'\t'}"
        fi
    fi

    if [[ -n "$target" && -d "$target" ]]; then
        cd "$target" || return 1
    fi
}

# 5. _gwt_complete: Bash Tab-completion for active gwt worktree labels.
_gwt_complete() {
    COMPREPLY=()
    if [[ "$COMP_CWORD" -gt 1 ]]; then
        return 0
    fi

    local cur="${COMP_WORDS[COMP_CWORD]}"
    local candidates="" label
    while IFS=$'\t' read -r label _; do
        [[ -n "$label" ]] && candidates+="${label}"$'\n'
    done < <(_gwt_entries)

    local IFS=$'\n'
    mapfile -t COMPREPLY < <(compgen -W "$candidates" -- "$cur")
}

if [[ -n "${BASH_VERSION:-}" ]]; then
    complete -F _gwt_complete gwt
fi

