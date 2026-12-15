#!/bin/bash
set -euo pipefail

BASE_URL="https://hackatime.hackclub.com"
CFG="$HOME/.wakatime.cfg"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEMO="${HACKATIME_DEMO:-0}"
if [[ "${1:-}" == "--demo" ]]; then
    DEMO=1
fi
DAILY_GOAL_MIN="${DAILY_GOAL_MIN:-60}"


for cmd in curl jq; do
    if ! command -v "$cmd" >/dev/null; then
        echo "Missing $cmd. Install it with brew install $cmd" >&2
        exit 1
    fi
done

if [[ -z "${HACKATIME_API_KEY:-}" && -f "$CFG" ]]; then
    HACKATIME_API_KEY=$(awk -F '=' '/^[[:space:]]*api_key/ { gsub(/[[:space:]]/, "", $2 ); print $2; exit }' "$CFG")
fi

if [[ -z "${HACKATIME_API_KEY:-}" ]] && (( ! DEMO )); then
    echo "No API key found. Starting in Demo mode..." >&2
    sleep 2
    DEMO=1
fi

demo_response() {
    local file
    case "$1" in
        */statusbar/today*) file="today.json" ;;
        *) echo "No demo data for $1" >&2; return 1;;
        esac
        cat "$SCRIPT_DIR/demo/$file"
}

api() {
    if (( DEMO )); then
        demo_response "$1"
        return
    fi

    printf 'Authorization: Bearer %s\n' "$HACKATIME_API_KEY" |
         curl -sSf --max-time 10 -H @- "$BASE_URL$1"
}

api /api/hackatime/v1/users/current/statusbar/today | jq .

box_title(){
    echo "+----------------------------------+"
    printf "|  %-32.32s|\n" "$1"
    echo "+----------------------------------+"
    echo
}

pause() {
    echo
    read -rp "  Press Enter to go back back..."
}

draw_bar() {
    local elapsed=$1 total=$2 fill=${3:-#}
    local width=30
    local filled=$((elapsed * width / total))
    local empty=$(( width - filled))
    local percent=$(( elapsed *100 / total ))

    printf "["
    printf '%*s' "$filled" "" | tr ' ' "$fill"
    printf '%*s' "$empty" "" | tr ' ' '_'
    printf "] %3d%%\n" "$percent"

}

days_ago() {
    if date -v-1d +%F >/dev/null 2>$1; then
        date -v-"$1"d +%F
    else
        date -d "$1 days ago" +%F
    fi
}

hbar(){
    printf '%*s' "$1" "" | tr ' ' "${2:-#}"
}

show_today() {
    local json text seconds minutes
    clear
    box_title "TODAY"

    if ! json=$(api /api/hackatime/v1/users/current/statusbar/today); then
        echo "  Couldn't reach Hackatime. Check your internet connection."
        pause
        return
    fi

    text=$(jq -r '.data.grand_total.text // "0m"' <<< "$json")
    seconds=$(jq -r '(.data.grand_total.total_seconds // 0) | floor' <<< "$json")
    minutes=$(( seconds / 60))

    printf " Coded today: %s\n\n" "$text"
    printf " Daily goal:   "
    if (( minutes >= DAILY_GOAL_MIN)); then
        draw_bar "$DAILY_GOAL_MIN" "$DAILY_GOAL_MIN"
        printf "  Goal reached! Great job!\n"
    else
        draw_bar "$minutes" "$DAILY_GOAL_MIN"
        printf " (%d left)\n" $(( DAILY_GOAL_MIN - minutes ))
    fi

    pause
}

show_week() {
    local json rows max day secs text len total average
    clear
    box_title "THIS WEEK"

    if ! json=$(api "/api/hackatime/v1/users/current/summaries?start=$(days_ago 6)&end=$(days_ago 0)"); then
        echo "  Couldn't reach Hackatime"
        pause
        return
    fi

    rows=$(jq -r '.data[] | [
        (.range.date | strptime("%Y-%m-%d") | mktime | strftime("%a %m/%d")),
        (.grand_total.total_seconds | floor),
        .grand_total.text
    ] | @tsv' <<< "$json")
    max=$(jq '[.data[].grand_total.total_seconds] | max // 0 | floor' <<< "$json")
    
    while IFS=$'\t' read -r day secs text; do
        if (( max > 0)); then
            len=$(( secs * 25 / max ))
        else
            len=0
        fi
        printf "  %s |%-25s %s\n" "$day" "$(hbar "$len")" "$text"
    done <<< "$rows"

    total=$(jq -r '.cumulative_total.text // "0m"' <<< "$json")
    average=$(jq -r '.daily_average.text // "0m"' <<< "$json")
    printf "\n Total: %s    Daily average: %s\n" "$total" "$average"
    pause
}

show_menu() {
    clear
    cat <<'EOF'
+----------------------------------+
|       H A C K A T I M E          |
+----------------------------------+
|  1) Today                        |
|  2) This week                    |
|  3) Top languages & projects     |
|  4) Leaderboard                  |
|  5) Who's hacking now            |
|  q) Quit                         |
+----------------------------------+
EOF

if (( DEMO )); then
    echo " [DEMO MODE: showing sample data ]"
fi

}

while true; do
    show_menu
    read -rp "  Choose: " choice
    case "$choice" in
        1) show_today ;;
        2|3|4|5) echo "  Coming soon!"; sleep 1 ;;
        q|Q) echo "  Bye!"; break ;;
        *) echo "   Not an option."; sleep 1 ;;
    esac
done