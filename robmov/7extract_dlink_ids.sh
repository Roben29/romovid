#!/bin/bash
set -euo pipefail

PREFIX="${PREFIX:-four}"

number_to_word() {
    local n="$1"
    local -a ones=(
        "" "one" "two" "three" "four" "five" "six" "seven" "eight" "nine"
        "ten" "eleven" "twelve" "thirteen" "fourteen" "fifteen" "sixteen"
        "seventeen" "eighteen" "nineteen"
    )
    local -a tens=(
        "" "" "twenty" "thirty" "forty" "fifty" "sixty" "seventy" "eighty" "ninety"
    )

    if [ "$n" -lt 20 ]; then
        printf '%s' "${ones[$n]}"
    elif [ "$n" -lt 100 ]; then
        local t=$((n / 10))
        local o=$((n % 10))
        printf '%s%s' "${tens[$t]}" "${ones[$o]}"
    else
        printf '%s' "$n"
    fi
}

extract_ids_from_file() {
    local html_file="$1"

    perl -0777 -ne '
        my $html = $_;
        my %seen;
        my @ids;

        while ($html =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bdownload\b[^"\x27]*["\x27][^>]*>}gis) {
            my $start = pos($html);
            my $depth = 1;
            my $end = $start;

            while ($html =~ m{<(/?)div\b[^>]*>}gis) {
                $depth += ($1 eq "/") ? -1 : 1;
                if ($depth == 0) {
                    $end = pos($html);
                    last;
                }
            }

            my $download_block = substr($html, $start, $end - $start);
            while ($download_block =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bdlink\b[^"\x27]*["\x27][^>]*>}gis) {
                my $lstart = pos($download_block);
                my $ldepth = 1;
                my $lend = $lstart;

                while ($download_block =~ m{<(/?)div\b[^>]*>}gis) {
                    $ldepth += ($1 eq "/") ? -1 : 1;
                    if ($ldepth == 0) {
                        $lend = pos($download_block);
                        last;
                    }
                }

                my $dlink_block = substr($download_block, $lstart, $lend - $lstart);
                while ($dlink_block =~ m{<a\b[^>]*\bhref=["\x27]([^"\x27]+)["\x27]}gis) {
                    my $href = $1;
                    if ($href =~ m{(\d+)/?(?:[?#].*)?$}) {
                        my $id = $1;
                        if (!$seen{$id}++) {
                            push @ids, $id;
                        }
                    }
                }
                pos($download_block) = $lend;
            }

            pos($html) = $end;
        }

        print join(", ", @ids) . "\n" if @ids;
    ' "$html_file"
}

main() {
    local -a files=()

    if [ "$#" -gt 0 ]; then
        files=("$@")
    else
        local i=1
        local word="" candidate=""
        while true; do
            word="$(number_to_word "$i")"
            candidate="${PREFIX}${word}.html"
            if [ -f "$candidate" ]; then
                files+=("$candidate")
                i=$((i + 1))
            else
                break
            fi
        done
    fi

    if [ "${#files[@]}" -eq 0 ]; then
        echo "No ${PREFIX}*.html files found." >&2
        exit 1
    fi

    local idx=1
    local f="" ids=""
    for f in "${files[@]}"; do
        if [ ! -f "$f" ]; then
            echo "epi $idx-> File not found ($f)"
        else
            ids="$(extract_ids_from_file "$f")"
            if [ -n "$ids" ]; then
                echo "epi $idx-> $ids"
            else
                echo "epi $idx-> Not found"
            fi
        fi
        idx=$((idx + 1))
    done

    shopt -s nullglob
    local -a html_files=(*.html)
    shopt -u nullglob
    if [ "${#html_files[@]}" -gt 0 ]; then
        rm -f -- "${html_files[@]}"
        echo ""
        echo "Deleted ${#html_files[@]} HTML file(s)."
    fi
}

main "$@"
