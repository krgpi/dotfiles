gh() {
    local -a args
    if [[ "$1" == "co" ]]; then
        args=("${@:2}")
    elif [[ "$1 $2" == "pr checkout" ]]; then
        args=("${@:3}")
    elif [[ "$1 $2" == "pr review" ]] && (( ${@[(I)-a|--approve]} )); then
        command gh "$@" || return
        gh_close_review_worktree "${@:3}"
        return
    elif [[ "$1" == "api" ]] && (( ${@[(I)(-[fF]|--(raw-|)field=|)event=APPROVE]} )) && [[ -n ${@[(r)(/|)repos/*/*/pulls/<->/reviews]} ]]; then
        local endpoint=${${${@[(r)(/|)repos/*/*/pulls/<->/reviews]}#/}#repos/}
        command gh "$@" || return
        gh_close_review_worktree "https://github.com/${${endpoint%/reviews}/\/pulls\///pull/}"
        return
    else
        command gh "$@"
        return
    fi
    local branch number root dir
    read -r branch number < <(command gh pr view "$args[1]" --json headRefName,number -q '"\(.headRefName) \(.number)"') || return
    dir=$(git worktree list --porcelain | awk -v b="branch refs/heads/$branch" '/^worktree /{w=substr($0,10)} $0==b{print w; exit}')
    if [[ -z "$dir" ]]; then
        root=$(git rev-parse --path-format=absolute --git-common-dir) || return
        root=${root:h}
        dir="${root:h}/${root:t}-worktrees/${branch//\//-}"
        git worktree add --detach "$dir" || return
        if ! (builtin cd "$dir" && command gh pr checkout "${args[@]}"); then
            git worktree remove --force "$dir"
            return 1
        fi
        if (( $+commands[orca] )); then
            orca worktree set --worktree "path:$dir" --pr "$number" >/dev/null
            local -a focus
            [[ -t 0 ]] && focus=(--focus)
            orca terminal create --worktree "path:$dir" $focus >/dev/null
        fi
    fi
    builtin cd "$dir" && echo "→ $dir"
}

gh_close_review_worktree() {
    (( $+commands[orca] )) || return
    local -a pr
    while (( $# )); do
        case "$1" in
            -R*|--repo|--repo=*) return ;;
            -b|--body|-F|--body-file) shift ;;
            -*) ;;
            *) pr=("$1") ;;
        esac
        shift
    done
    local branch number dir main
    read -r branch number < <(command gh pr view "${pr[@]}" --json headRefName,number -q '"\(.headRefName) \(.number)"') || return
    dir=$(git worktree list --porcelain | awk -v b="branch refs/heads/$branch" '/^worktree /{w=substr($0,10)} $0==b{print w; exit}')
    main=$(git rev-parse --path-format=absolute --git-common-dir) || return
    main=${main:h}
    [[ -n "$dir" && "$dir" != "$main" ]] || return
    [[ $(orca worktree show --worktree "path:$dir" --json | jq -r '.result.worktree.linkedPR') == "$number" ]] || return
    if [[ "$PWD/" == "$dir/"* ]]; then
        orca terminal create --worktree "path:$main" --focus --command "orca worktree rm --worktree ${(q)${:-path:$dir}} 2> >(grep -v 'archive hook skipped' >&2) >/dev/null && echo ${(q)${:-✕ $dir}}" >/dev/null
        return
    fi
    orca worktree rm --worktree "path:$dir" 2> >(grep -v 'archive hook skipped' >&2) >/dev/null && echo "✕ $dir"
}
