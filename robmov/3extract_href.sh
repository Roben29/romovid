#!/bin/bash
set -euo pipefail
BASE_URL="${BASE_URL:-}"
main() {
    local html_file="${1:-one.html}"
    local class_name="${2:-f}"

    if [ ! -f "$html_file" ]; then
        echo "Error: file not found: $html_file" >&2
        exit 1
    fi

    local results
    results="$(CLASS_NAME="$class_name" perl -0777 -ne '
        my $cls = quotemeta($ENV{CLASS_NAME});
        while (m{<div\b[^>]*\bclass=["\x27][^"\x27]*\b$cls\b[^"\x27]*["\x27][^>]*>(.*?)</div>}gis) {
            my $block = $1;
            while ($block =~ m{<a\b[^>]*\bhref=["\x27]([^"\x27]+)["\x27]}gis) {
                print "$1\n";
            }
        }
    ' "$html_file")"

    if [ -z "$results" ]; then
        echo "No href found inside class=\"$class_name\" in $html_file."
        exit 0
    fi

   printf '%s\n' "https://moviesda36.com$results"
    
}

main "$@"
