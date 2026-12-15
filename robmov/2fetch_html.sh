#!/bin/bash
set -euo pipefail

validate_url() {
    case "$1" in
        http://*|https://*)
            return 0
            ;;
        *)
            return 1
            ;;
    esac
}

main() {
    local url="" output_file=""

    while true; do
        printf 'Enter website URL (https://...): '
        IFS= read -r url || exit 1
        url="$(printf '%s' "$url" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"

        if [ -z "$url" ]; then
            echo "URL cannot be empty. Please try again."
            continue
        fi

        if ! validate_url "$url"; then
            echo "URL must start with http:// or https:// (do not include view-source:)."
            continue
        fi

        break
    done

    printf 'Enter output file name [website.html]: '
    IFS= read -r output_file || exit 1
    output_file="$(printf '%s' "$output_file" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
    output_file="${output_file:-website.html}"

    echo "Fetching HTML from: $url"
    curl -fsSL -A "ROBEN-TV-HTML-Fetcher/1.0" "$url" -o "$output_file"

    local size
    size=$(wc -c < "$output_file" | tr -d ' ')
    echo "Saved HTML to $output_file ($size bytes)"
}

main
