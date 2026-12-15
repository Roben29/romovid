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

extract_epi_number() {
    local url="$1"
    printf '%s' "$url" | perl -ne '
        if (m/(?:^|[^a-z0-9])epi(?:sode)?[-_]?0*([1-9][0-9]*)(?:[^0-9]|$)/i) {
            print "$1\n";
        }
    '
}

split_urls() {
    local raw_line="$1"
    printf '%s' "$raw_line" | perl -ne '
        chomp;
        for my $tok (split(/\s+/)) {
            for my $u (split(/(?=(?:https?|HTTPS?):\/\/)/, $tok)) {
                next unless $u =~ m{^https?://}i;
                print "$u\n";
            }
        }
    '
}

main() {
    local count_input=""
    while true; do
        printf 'Enter the number of URLs: '
        IFS= read -r count_input || exit 1
        count_input="$(printf '%s' "$count_input" | tr -d '[:space:]')"
        if printf '%s' "$count_input" | grep -Eq '^[1-9][0-9]*$'; then
            break
        fi
        echo "Please enter a valid positive number (e.g. 3)."
    done

    local urls_raw=""
    local -a urls=()
    while true; do
        printf 'Enter all %s URLs in one line: ' "$count_input"
        IFS= read -r urls_raw || exit 1

        urls=()
        while IFS= read -r line; do
            [ -n "$line" ] && urls+=("$line")
        done < <(split_urls "$urls_raw")

        if [ "${#urls[@]}" -ne "$count_input" ]; then
            echo "Found ${#urls[@]} valid URL(s), expected $count_input. Please try again."
            continue
        fi
        break
    done

    local i=1
    local url="" filename="" word="" epi_num="" target_num=""
    for url in "${urls[@]}"; do
        epi_num="$(extract_epi_number "$url")"
        if [ -n "$epi_num" ]; then
            target_num="$epi_num"
        else
            target_num="$i"
        fi
        word="$(number_to_word "$target_num")"
        filename="${PREFIX}${word}.html"
        echo "[$i/$count_input] Fetching $url -> $filename"
        if curl -fsSL -A "ROBEN-TV-HTML-Fetcher/1.0" "$url" -o "$filename"; then
            local size
            size=$(wc -c < "$filename" | tr -d ' ')
            echo "Saved $filename ($size bytes)"
        else
            echo "Failed to fetch $url" >&2
        fi
        i=$((i + 1))
    done
}

main "$@"
