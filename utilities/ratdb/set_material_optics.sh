#!/usr/bin/env bash
# Overwrite the 5 reflectiviy values of the OPTICS_ANNIE.ratdb table.
# usage: set_material_optics.sh <tyvek_wrapper_ANNIE> <polyethylene_white> <pvc_white> <polyethylene_black> <pvc_black>
#        (always overwrites OPTICS_ANNIE.ratdb)
set -euo pipefail

# Locate OPTICS_ANNIE.ratdb relative to this script's directory
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
RATDB_FILE="${SCRIPT_DIR}/../../ratdb/ANNIE/OPTICS_ANNIE.ratdb"

if [[ $# -ne 5 ]]; then
    echo "Usage: $0 <tyvek_wrapper_ANNIE> <polyethylene_white> <pvc_white> <polyethylene_black> <pvc_black>" >&2
    exit 1
fi

# Validate that all arguments are valid non-negative numbers (int or float)
float_re='^[0-9]+([.][0-9]+)?$'
for arg in "$@"; do
    if [[ ! "$arg" =~ $float_re ]]; then
        echo "Error: '$arg' is not a valid non-negative float." >&2
        exit 1
    fi
done

if [[ ! -f "$RATDB_FILE" ]]; then
    echo "Error: File not found at $RATDB_FILE" >&2
    exit 1
fi

TMP_FILE="$(mktemp)"
trap 'rm -f "$TMP_FILE"' EXIT

LC_NUMERIC=C awk -v v1="$1" -v v2="$2" -v v3="$3" -v v4="$4" -v v5="$5" '
BEGIN {
    vals["tyvek_wrapper_ANNIE"] = v1
    vals["polyethylene_white"]  = v2
    vals["pvc_white"]           = v3
    vals["polyethylene_black"]  = v4
    vals["pvc_black"]           = v5
}
/^[[:space:]]*index:/ {
    current_index = $0
    sub(/.*index:[[:space:]]*"/, "", current_index)
    sub(/".*/, "", current_index)
}
/^[[:space:]]*REFLECTIVITY_value2:/ {
    if (current_index in vals) {
        v = sprintf("%.4f", vals[current_index])
        sub(/\[[^]]*\]/, "[" v ", " v ", ]")
    }
}
{ print }
' "$RATDB_FILE" > "$TMP_FILE"

mv "$TMP_FILE" "$RATDB_FILE"
echo "Updated $RATDB_FILE successfully."

