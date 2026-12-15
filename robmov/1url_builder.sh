#!/bin/bash
set -euo pipefail

BASE_URL="${BASE_URL:-https://moviesda36.com}"

LANGUAGE="${LANGUAGE:-tamil}"

slugify() {
    printf '%s' "$1" \
        | tr '[:upper:]' '[:lower:]' \
        | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g'
}

normalize_type() {
    local input
    input="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]' | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
    case "$input" in
        movie|m)
            printf 'movie'
            return 0
            ;;
        series|web-series|"web series"|s)
            printf 'web-series'
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

is_valid_year() {
    printf '%s' "$1" | grep -Eq '^[0-9]{4}$'
}

build_url() {
    local slug="$1"
    local year="$2"
    local media_type="$3"
    local clean_base="${BASE_URL%/}"
    printf '%s/%s-%s-%s-%s/\n' "$clean_base" "$slug" "$year" "$LANGUAGE" "$media_type"
}

main() {
    local name="" slug="" year="" raw_type="" media_type=""

    if [ "$#" -eq 3 ]; then
        slug="$(slugify "$1")"
        year="$2"
        if [ -z "$slug" ]; then
            echo "Error: invalid movie/series name." >&2
            exit 1
        fi
        if ! is_valid_year "$year"; then
            echo "Error: year must be 4 digits (e.g. 2026)." >&2
            exit 1
        fi
        if ! media_type="$(normalize_type "$3")"; then
            echo "Error: type must be 'movie' or 'series'." >&2
            exit 1
        fi
        build_url "$slug" "$year" "$media_type"
        exit 0
    fi

    while true; do
        printf 'Enter movie/series name: '
        IFS= read -r name || exit 1
        slug="$(slugify "$name")"
        if [ -n "$slug" ]; then
            break
        fi
        echo "Please enter a valid name."
    done

    while true; do
        printf 'Enter year (e.g. 2026): '
        IFS= read -r year || exit 1
        year="$(printf '%s' "$year" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
        if is_valid_year "$year"; then
            break
        fi
        echo "Please enter a valid 4-digit year."
    done

    while true; do
        printf 'Movie or Series? (movie / series): '
        IFS= read -r raw_type || exit 1
        if media_type="$(normalize_type "$raw_type")"; then
            break
        fi
        echo "Please enter 'movie' or 'series'."
    done

    echo ""
    echo "Generated URL:"
    build_url "$slug" "$year" "$media_type"
}

main "$@"
