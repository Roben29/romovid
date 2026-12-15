#!/bin/bash
set -euo pipefail
BASE_URL="${BASE_URL:-}"
extract_hrefs() {
    local html_file="$1"
    local class_name="$2"

    CLASS_NAME="$class_name" perl -0777 -ne '
        my $cls = quotemeta($ENV{CLASS_NAME});
        while (m{<div\b[^>]*\bclass=["\x27][^"\x27]*\b$cls\b[^"\x27]*["\x27][^>]*>(.*?)</div>}gis) {
            my $block = $1;
            while ($block =~ m{<a\b[^>]*\bhref=["\x27]([^"\x27]+)["\x27]}gis) {
                print "$1\n";
            }
        }
    ' "$html_file"
}

select_by_quality() {
    local hrefs="$1"
    local match_1080p=""
    local match_720p=""
    local line=""

    while IFS= read -r line; do
        [ -z "$line" ] && continue
        case "$(printf '%s' "$line" | tr '[:upper:]' '[:lower:]')" in
            *1080p*)
                if [ -z "$match_1080p" ]; then
                    match_1080p="$line"
                fi
                ;;
            *720p*)
                if [ -z "$match_720p" ]; then
                    match_720p="$line"
                fi
                ;;
        esac
    done <<< "$hrefs"

    if [ -n "$match_1080p" ]; then
        printf '%s\n' "$match_1080p"
    elif [ -n "$match_720p" ]; then
        printf '%s\n' "$match_720p"
    else
        return 1
    fi
}

main() {
    local html_file="${1:-two.html}"
    local class_name="${2:-f}"

    if [ ! -f "$html_file" ]; then
        echo "Error: file not found: $html_file" >&2
        exit 1
    fi

    local hrefs
    hrefs="$(extract_hrefs "$html_file" "$class_name")"

    if [ -z "$hrefs" ]; then
        echo "No href found inside class=\"$class_name\" in $html_file."
        exit 0
    fi

    local selected=""
    if selected="$(select_by_quality "$hrefs")"; then
        printf '%s\n' "https://moviesda36.com$selected"
    else
        echo "No 1080p or 720p href found inside class=\"$class_name\" in $html_file."
    fi
}

main "$@"
