#!/bin/bash
set -euo pipefail

BASE_URL="${BASE_URL:-https://moviesda36.com}"
LANGUAGE="tamil"
PREFIX="four"
USER_AGENT="ROBEN-TV-HTML-Fetcher/1.0"

# --- Helper Functions ---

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

resolve_url() {
    local url="$1"
    local clean_base="${BASE_URL%/}"
    case "$url" in
        http://*|https://*)
            printf '%s' "$url"
            ;;
        /*)
            printf '%s%s' "$clean_base" "$url"
            ;;
        *)
            printf '%s/%s' "$clean_base" "$url"
            ;;
    esac
}

fetch_html() {
    local url="$1"
    local output_file="$2"
    echo "Fetching: $url -> $output_file"
    curl -fsSL -A "$USER_AGENT" "$url" -o "$output_file"
    local size
    size=$(wc -c < "$output_file" | tr -d ' ')
    echo "Saved $output_file ($size bytes)"
}

extract_class_hrefs() {
    local html_file="$1"
    local class_name="${2:-f}"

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
                [ -z "$match_1080p" ] && match_1080p="$line"
                ;;
            *720p*)
                [ -z "$match_720p" ] && match_720p="$line"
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

extract_folder_left_hrefs() {
    local html_file="$1"

    perl -0777 -ne '
        my $html = $_;

        while ($html =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bfolder\b[^"\x27]*["\x27][^>]*>}gis) {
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

            my $folder_block = substr($html, $start, $end - $start);
            while ($folder_block =~ m{<div\b[^>]*\bclass=["\x27][^"\x27]*\bleft\b[^"\x27]*["\x27][^>]*>}gis) {
                my $lstart = pos($folder_block);
                my $ldepth = 1;
                my $lend = $lstart;

                while ($folder_block =~ m{<(/?)div\b[^>]*>}gis) {
                    $ldepth += ($1 eq "/") ? -1 : 1;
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

# --- Main Pipeline ---

main() {
    # Step 1: Build initial URL (1url_builder.sh)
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
    else
        while true; do
            printf 'Enter movie/series name: '
            IFS= read -r name || exit 1
            slug="$(slugify "$name")"
            [ -n "$slug" ] && break
            echo "Please enter a valid name."
        done

        while true; do
            printf 'Enter year (e.g. 2026): '
            IFS= read -r year || exit 1
            year="$(printf '%s' "$year" | sed -E 's/^[[:space:]]+|[[:space:]]+$//g')"
            is_valid_year "$year" && break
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
    fi

    local clean_base="${BASE_URL%/}"
    local url1="${clean_base}/${slug}-${year}-${LANGUAGE}-${media_type}/"
    echo ""
    echo "--- Step 1 & 2: Fetch one.html ---"
    fetch_html "$url1" "one.html"

    # Step 3 & 4: Extract href from one.html -> fetch two.html
    echo ""
    echo "--- Step 3 & 4: Extract href & fetch two.html ---"
    local step3_hrefs url2
    step3_hrefs="$(extract_class_hrefs "one.html" "f")"
    url2="$(printf '%s\n' "$step3_hrefs" | sed -n '1p')"

    if [ -z "$url2" ]; then
        echo "Error: No href found inside class=\"f\" in one.html." >&2
        exit 1
    fi
    url2="$(resolve_url "$url2")"
    fetch_html "$url2" "two.html"

    # Step 5 & 6: Select 1080p/720p href from two.html -> fetch three.html
    echo ""
    echo "--- Step 5 & 6: Select quality href & fetch three.html ---"
    local step4_hrefs url3
    step4_hrefs="$(extract_class_hrefs "two.html" "f")"
    if [ -z "$step4_hrefs" ]; then
        echo "Error: No href found inside class=\"f\" in two.html." >&2
        exit 1
    fi

    if ! url3="$(select_by_quality "$step4_hrefs")"; then
        echo "Error: No 1080p or 720p href found inside class=\"f\" in two.html." >&2
        exit 1
    fi
    url3="$(resolve_url "$url3")"
    fetch_html "$url3" "three.html"

    # Step 7: Extract folder hrefs from three.html (5extract_folder_hrefs.sh)
    echo ""
    echo "--- Step 7: Extract folder URLs from three.html ---"
    local raw_folder_hrefs
    raw_folder_hrefs="$(extract_folder_left_hrefs "three.html")"

    local -a urls=()
    local line=""
    if [ -n "$raw_folder_hrefs" ]; then
        while IFS= read -r line; do
            [ -z "$line" ] && continue
            urls+=("$(resolve_url "$line")")
        done <<< "$raw_folder_hrefs"
    fi

    local count="${#urls[@]}"
    echo "Total URLs found: $count"
    if [ "$count" -eq 0 ]; then
        echo "Error: No folder URLs found in three.html." >&2
        exit 1
    fi

    # Step 8: Fetch all episode HTMLs (6fetch_many_html.sh)
    echo ""
    echo "--- Step 8: Fetching $count page(s) ---"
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
        echo "[$i/$count] Fetching $url -> $filename"
        if curl -fsSL -A "$USER_AGENT" "$url" -o "$filename"; then
            local size
            size=$(wc -c < "$filename" | tr -d ' ')
            echo "Saved $filename ($size bytes)"
        else
            echo "Failed to fetch $url" >&2
        fi
        i=$((i + 1))
    done

    # Step 9: Extract dlink IDs & cleanup (7extract_dlink_ids.sh)
    echo ""
    echo "--- Final Output ---"
    local -a files=()
    local k=1
    local candidate=""
    while true; do
        word="$(number_to_word "$k")"
        candidate="${PREFIX}${word}.html"
        if [ -f "$candidate" ]; then
            files+=("$candidate")
            k=$((k + 1))
        else
            break
        fi
    done

    if [ "${#files[@]}" -eq 0 ]; then
        echo "No ${PREFIX}*.html files found." >&2
        exit 1
    fi

    local idx=1
    local f="" ids=""
    echo "download links:"
    for f in "${files[@]}"; do
        ids="$(extract_ids_from_file "$f")"
        if [ -n "$ids" ]; then
            echo "epi $idx-> https://movies.downloadpage.xyz/download/page/$ids"
        else
            echo "epi $idx-> Not found"
        fi
        idx=$((idx + 1))
    done
    echo "online stream likes:"
    for f in "${files[@]}"; do
        ids="$(extract_ids_from_file "$f")"
        if [ -n "$ids" ]; then
            echo "epi $idx-> https://play.onestream.today/stream/page/$ids"
        else
            echo "epi $idx-> Not found"
        fi
        idx=$((idx + 1))
    done

    # Cleanup all generated .html files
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