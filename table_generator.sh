#!/bin/bash

# Generates SCRIPT_TABLE.md from the header comments of every script.
# Expected header (after the shebang):
#   # Description of the script
#   # status: tested
#   # published by: Name
#   # published on: YYYY-MM-DD

set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

OUTPUT_FILE="SCRIPT_TABLE.md"

# get_field <script> <field> <default>
get_field() {
    local value
    value=$(sed -n "s/^# $2: *//Ip" "$1" | head -n 1)
    echo "${value:-$3}"
}

ROWS=$(
    git ls-files --cached --others --exclude-standard -- '*.sh' '*.py' | while IFS= read -r script; do
        [[ "$script" == "table_generator.sh" || "$script" == lib/* || ! -f "$script" ]] && continue

        description=$(sed -n 's/^# //p' "$script" | head -n 1)
        published_on=$(get_field "$script" "published on" "Unknown")

        printf '%s\t| [%s](%s) | %s | %s | %s | %s |\n' \
            "$published_on" "$(basename "$script")" "$script" "${description:-Description not set}" \
            "$(get_field "$script" "status" "Not tested")" \
            "$(get_field "$script" "published by" "Unknown")" "$published_on"
    done | sort -t $'\t' -k1,1r -k2,2 | cut -f 2-
)

cat > "$OUTPUT_FILE" <<EOF
| Script | Description | Status | Published By | Published On |
| --- | --- | --- | --- | --- |
$ROWS
EOF

echo "Markdown table generated in $OUTPUT_FILE, sorted by Published On date."
