#!/bin/bash
input=$(cat)

model=$(echo "$input" | jq -r '.model.display_name // empty')
cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // empty')
branch=""
[ -n "$cwd" ] && branch=$(git -C "$cwd" rev-parse --abbrev-ref HEAD 2>/dev/null)
used_pct=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
effort=$(echo "$input" | jq -r '.effort.level // empty')
five_pct=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
seven_pct=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
five_resets=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // empty')
seven_resets=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // empty')
vim_mode=$(echo "$input" | jq -r '.vim.mode // empty')

now=$(date +%s)

fmt_remaining() {
    local resets=$1
    local max_unit=$2
    local diff=$(( resets - now ))
    [ "$diff" -le 0 ] && echo "0m" && return
    if [ "$max_unit" = "d" ]; then
        local d=$(( diff / 86400 ))
        local h=$(( (diff % 86400) / 3600 ))
        [ "$d" -gt 0 ] && echo "${d}d${h}h" || echo "${h}h"
    else
        local h=$(( diff / 3600 ))
        local m=$(( (diff % 3600) / 60 ))
        [ "$h" -gt 0 ] && echo "${h}h${m}m" || echo "${m}m"
    fi
}

out=""

case "$vim_mode" in
    NORMAL) out="\033[48;2;89;192;255m\033[38;2;44;48;57;1m NORMAL \033[0m" ;;
    INSERT) out="\033[48;2;167;209;111m\033[38;2;44;48;57;1m INSERT \033[0m" ;;
    VISUAL*) out="\033[48;2;185;177;247m\033[38;2;44;48;57;1m ${vim_mode} \033[0m" ;;
esac

if [ -n "$model" ]; then
    if [ -n "$CLAUDE_CONFIG_DIR" ]; then
        account_file="$CLAUDE_CONFIG_DIR/.claude.json"
    else
        account_file="$HOME/.claude.json"
    fi
    domain=$(jq -r '.oauthAccount.emailAddress // empty' "$account_file" 2>/dev/null)
    domain=${domain#*@}
    if [ "$CLAUDE_CONFIG_DIR" = "$HOME/.claude-work" ]; then
        model_str="\033[48;2;150;115;57m\033[97;1m ${domain:-WORK} \033[0m \033[36m${model}\033[0m"
    else
        model_str="\033[48;2;80;80;80m\033[97;1m ${domain:-DEFAULT} \033[0m \033[36m${model}\033[0m"
    fi
    [ -n "$out" ] && out="${out} ${model_str}" || out="${model_str}"
fi

if [ -n "$branch" ]; then
    branch_str="\033[34m⎇ ${branch}\033[0m"
    [ -n "$out" ] && out="${out}  ${branch_str}" || out="${branch_str}"
fi

if [ -n "$used_pct" ]; then
    filled=$(awk "BEGIN {f=int($used_pct/10); if(f>10)f=10; print f}")
    empty=$((10 - filled))
    bar=$(awk -v f="$filled" -v e="$empty" 'BEGIN{for(i=0;i<f;i++) printf "█"; for(i=0;i<e;i++) printf "░"}')
    pct_int=$(printf '%.0f' "$used_pct")
    if [ "$pct_int" -ge 80 ]; then
        bar_color="\033[31m"
    elif [ "$pct_int" -ge 50 ]; then
        bar_color="\033[33m"
    else
        bar_color="\033[32m"
    fi
    ctx="${bar_color}[${bar}] ${pct_int}%\033[0m"
    [ -n "$out" ] && out="${out}  ${ctx}" || out="${ctx}"
fi

if [ -n "$effort" ]; then
    effort_str="\033[33m${effort}\033[0m"
    [ -n "$out" ] && out="${out}  ${effort_str}" || out="${effort_str}"
fi

rate=""
if [ -n "$five_pct" ]; then
    five_rem=""
    [ -n "$five_resets" ] && five_rem="($(fmt_remaining "$five_resets" "h"))"
    rate="5h:残$(awk -v p="$five_pct" 'BEGIN{printf "%.0f", 100-p}')%${five_rem}"
fi
if [ -n "$seven_pct" ]; then
    seven_rem=""
    [ -n "$seven_resets" ] && seven_rem="($(fmt_remaining "$seven_resets" "d"))"
    [ -n "$rate" ] && rate="${rate} "
    rate="${rate}7d:残$(awk -v p="$seven_pct" 'BEGIN{printf "%.0f", 100-p}')%${seven_rem}"
fi
if [ -n "$rate" ]; then
    rate_str="\033[35m${rate}\033[0m"
    [ -n "$out" ] && out="${out}  ${rate_str}" || out="${rate_str}"
fi

host_str="\033[37m@$(hostname -s)\033[0m"
[ -n "$out" ] && out="${out}  ${host_str}" || out="${host_str}"

printf '%b\n' "${out}"
