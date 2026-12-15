#!/bin/bash
set -euo pipefail

BASE_URL="${BASE_URL:-https://moviesda36.com}"

extract_folder_left_hrefs() {
    local html_file="$1"

    perl -0777 -ne '
        my $html = $_;
        my $pos = 0;

        while ($html =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bfolder\b[^"\x27]*["\x27][^>]*>}gis) {
            my $start = pos($html);
            my $depth = 1;
            my $end = $start;

            while ($html =~ m{<(/?)div\b[^>]*>}gis) {
                if ($1 eq "/") {
                    $depth--;
                } else {
                    $depth++;
                }
                if ($depth == 0) {
                    $end = pos($html);
                    last;
                }
            }

            my $folder_block = substr($html, $start, $end - $start);
            while ($folder_block =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bleft\b[^"\x27]*["\x27][^>]*>}gis) {
                my $lstart = pos($folder_block);
                my $ldepth = 1;
                my $lend = $lstart;

                while ($folder_block =~ m{<(/?)div\b[^>]*>}gis) {
                    if ($1 eq "/") {
                        $ldepth--;
                    } else {
                        $ldepth++;
                    }
                    if ($ldepth == 0) {
                        $lend = pos($folder_block);
                        last;
                    }
                }

                my $left_block = substr($folder_block, $lstart, $lend - $lstart);
                while ($left_block =~ m{<a\b[^>]*\bhref=["\x27]([^"\x27]+)["\x27]}gis) {
                    print "$1\n";
                }
                pos($folder_block) = $lend;
            }

            pos($html) = $end;
        }
    ' "$html_file"
}

main() {
    local html_file="${1:-}"

    if [ -z "$html_file" ]; then
        printf 'Enter HTML file path [three.html]: '
        IFS= read -r html_file || exit 1
        html_file="${html_file:-three.html}"
    fi

    if [ ! -f "$html_file" ]; then
        echo "Error: file not found: $html_file" >&2
        exit 1
    fi

    local hrefs
    hrefs="$(extract_folder_left_hrefs "$html_file")"

    local count=0
    local clean_base="${BASE_URL%/}"
    local line=""
    if [ -n "$hrefs" ]; then
        while IFS= read -r line; do
            [ -z "$line" ] && continue
            case "$line" in
                http://*|https://*)
                    printf '%s\n' "$line"
                    ;;
                /*)
                    printf '%s%s\n' "$clean_base" "$line"
                    ;;
                *)
                    printf '%s/%s\n' "$clean_base" "$line"
                    ;;
            esac
            count=$((count + 1))
        done <<< "$hrefs"
    fi

    echo ""
    echo "Total URLs found: $count"
}

main "$@"
