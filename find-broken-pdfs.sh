#!/usr/bin/env bash

set -uo pipefail

# Usage:
#   ./find-broken-pdfs.sh
#   ./find-broken-pdfs.sh output.csv
#   ./find-broken-pdfs.sh output.csv /path/to/pdf/library
#
# Default:
#   output CSV: grimmory_pdf_issues.csv
#   scan root:  current directory
#
# Optional timeout override:
#   QPDF_TIMEOUT_SECONDS=300 ./find-broken-pdfs.sh

START_TIME="$(date +%s)"

OUTPUT_CSV="${1:-grimmory_pdf_issues.csv}"
SCAN_ROOT="${2:-.}"

QPDF_TIMEOUT_SECONDS="${QPDF_TIMEOUT_SECONDS:-180}"

# Grimmory-broken pattern confirmed from your known-broken PDFs.
GRIMMORY_PATTERN_1="catalog /Type entry missing or invalid"
GRIMMORY_PATTERN_2="dictionary key /Pages"
GRIMMORY_PATTERN_3="object of type null"

if ! command -v qpdf >/dev/null 2>&1; then
    echo "ERROR: qpdf is not installed or not in PATH."
    echo "Install it with:"
    echo "  sudo apt update && sudo apt install qpdf"
    exit 1
fi

if ! command -v timeout >/dev/null 2>&1; then
    echo "ERROR: the 'timeout' command is not available."
    echo "On Ubuntu it should normally be included with coreutils."
    exit 1
fi

format_runtime() {
    local seconds="$1"
    local hours=$(( seconds / 3600 ))
    local minutes=$(( (seconds % 3600) / 60 ))
    local secs=$(( seconds % 60 ))

    if (( hours > 0 )); then
        printf "%dh %dm %ds" "$hours" "$minutes" "$secs"
    elif (( minutes > 0 )); then
        printf "%dm %ds" "$minutes" "$secs"
    else
        printf "%ds" "$secs"
    fi
}

csv_escape() {
    local value="$1"
    value="${value//\"/\"\"}"
    printf '"%s"' "$value"
}

write_csv_row() {
    local pdf="$1"
    local issue="$2"
    local abs_pdf
    local filename
    local dirpath

    abs_pdf="$(realpath "$pdf" 2>/dev/null || printf '%s' "$pdf")"
    filename="$(basename "$abs_pdf")"
    dirpath="$(dirname "$abs_pdf")"

    {
        csv_escape "$filename"
        printf ','
        csv_escape "$dirpath"
        printf ','
        csv_escape "$issue"
        printf '\n'
    } >> "$OUTPUT_CSV"
}

truncate_middle() {
    local text="$1"
    local max_length="${2:-100}"

    if (( max_length < 10 )); then
        max_length=10
    fi

    if (( ${#text} <= max_length )); then
        printf "%s" "$text"
    else
        local keep=$(( (max_length - 3) / 2 ))
        printf "%s...%s" "${text:0:keep}" "${text: -keep}"
    fi
}

terminal_width() {
    if command -v tput >/dev/null 2>&1 && [[ -t 1 ]]; then
        tput cols 2>/dev/null || printf "120"
    else
        printf "120"
    fi
}

one_line_summary() {
    local label="$1"
    local text="$2"
    local summary

    summary="$(printf "%s" "$text" | tr '\r\n\t' '   ' | sed -E 's/[[:space:]]+/ /g; s/^ //; s/ $//')"

    if (( ${#summary} > 500 )); then
        summary="${summary:0:500}..."
    fi

    printf "%s: %s" "$label" "$summary"
}

print_progress() {
    local current="$1"
    local total="$2"
    local grimmory_count="$3"
    local serious_count="$4"
    local timeout_count="$5"
    local current_file="$6"

    local percent=$(( current * 100 / total ))
    local cols
    local prefix
    local max_file_length
    local shown_file

    cols="$(terminal_width)"

    prefix="$(printf '[%3d%%] %d/%d | Grimmory: %d | Serious other: %d | Timeouts: %d | ' \
        "$percent" "$current" "$total" "$grimmory_count" "$serious_count" "$timeout_count")"

    max_file_length=$(( cols - ${#prefix} - 1 ))

    if (( max_file_length < 20 )); then
        max_file_length=20
    fi

    shown_file="$(truncate_middle "$current_file" "$max_file_length")"

    printf '\r\033[2K%s%s' "$prefix" "$shown_file"
}

echo "Finding PDFs under: $SCAN_ROOT"
echo

PDF_LIST="$(mktemp)"
trap 'rm -f "$PDF_LIST"' EXIT

find "$SCAN_ROOT" -type f -iname '*.pdf' -print0 > "$PDF_LIST"

TOTAL="$(tr -cd '\0' < "$PDF_LIST" | wc -c | tr -d ' ')"

if (( TOTAL == 0 )); then
    echo "No PDF files found under: $SCAN_ROOT"
    END_TIME="$(date +%s)"
    RUNTIME_SECONDS=$(( END_TIME - START_TIME ))
    echo "Total runtime: $(format_runtime "$RUNTIME_SECONDS")"
    exit 0
fi

echo "Total PDFs found: $TOTAL"
echo "Writing PDF issue list to: $OUTPUT_CSV"
echo "Timeout per PDF: ${QPDF_TIMEOUT_SECONDS} seconds"
echo

printf '"filename","path","issue"\n' > "$OUTPUT_CSV"

current=0
grimmory_count=0
serious_other_count=0
timeout_count=0

while IFS= read -r -d '' pdf; do
    ((current++))

    print_progress "$current" "$TOTAL" "$grimmory_count" "$serious_other_count" "$timeout_count" "$pdf"

    qpdf_output="$(timeout "$QPDF_TIMEOUT_SECONDS" qpdf --check "$pdf" 2>&1)"
    qpdf_status=$?

    if grep -Fqi "$GRIMMORY_PATTERN_1" <<< "$qpdf_output" \
       && grep -Fqi "$GRIMMORY_PATTERN_2" <<< "$qpdf_output" \
       && grep -Fqi "$GRIMMORY_PATTERN_3" <<< "$qpdf_output"; then

        ((grimmory_count++))
        write_csv_row "$pdf" "GRIMMORY_PATTERN: catalog /Type invalid or missing; /Pages points to null/non-dictionary object"

    elif [[ "$qpdf_status" -eq 124 ]]; then
        ((timeout_count++))
        write_csv_row "$pdf" "TIMEOUT: qpdf check exceeded ${QPDF_TIMEOUT_SECONDS} seconds"

    elif [[ "$qpdf_status" -eq 2 ]]; then
        ((serious_other_count++))
        issue="$(one_line_summary "QPDF_ERROR_EXIT_2" "$qpdf_output")"
        write_csv_row "$pdf" "$issue"

    elif [[ "$qpdf_status" -ne 0 && "$qpdf_status" -ne 3 ]]; then
        ((serious_other_count++))
        issue="$(one_line_summary "UNEXPECTED_QPDF_EXIT_${qpdf_status}" "$qpdf_output")"
        write_csv_row "$pdf" "$issue"
    fi

done < "$PDF_LIST"

printf '\r\033[2K'

END_TIME="$(date +%s)"
RUNTIME_SECONDS=$(( END_TIME - START_TIME ))

echo "Done."
echo "PDFs scanned: $TOTAL"
echo "Grimmory-pattern broken PDFs found: $grimmory_count"
echo "Other serious qpdf errors logged: $serious_other_count"
echo "Timed-out PDF checks logged: $timeout_count"
echo "Total runtime: $(format_runtime "$RUNTIME_SECONDS")"
echo "CSV saved to: $OUTPUT_CSV"