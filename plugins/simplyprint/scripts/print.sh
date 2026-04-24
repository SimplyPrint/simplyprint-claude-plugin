#!/usr/bin/env bash
# Start a print on one or more SimplyPrint printers.
#
# File sources (pick exactly one):
#   --file <path>            local file; uploaded first via files.simplyprint.io
#   --file-id <hex>          API file id from a previous upload
#   --queue-item-id <n>      existing print queue item
#   --filesystem <uid>       user-file uid (UserFile.uid) already in the user's library
#
# On success, prints one `JOB_ID=<n>` line per printer to stdout.
# All human-readable output and errors go to stderr.
#
# Usage:
#   print.sh (--file <path> | --file-id <hex> | --queue-item-id <n> | --filesystem <uid>)
#            --printer-id <csv>
#            [--custom-fields <json>] [--company-id <id>] [--api-key <key>]
#            [--base-url <url>] [--files-base-url <url>]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat 1>&2 <<'EOF'
Usage: print.sh (--file <path> | --file-id <hex> | --queue-item-id <n> | --filesystem <uid>) --printer-id <csv> [options]

File source (choose exactly one):
  --file <path>            Local file to upload before printing.
  --file-id <hex>          Existing API file id (from files.simplyprint.io).
  --queue-item-id <n>      Existing queue item (will be used via queue_file).
  --filesystem <uid>       Existing user-file UID (UserFile.uid).

Required:
  --printer-id <csv>       One or more printer ids, comma-separated.

Options:
  --custom-fields <json>   JSON array of PRINT_JOB custom field submissions.
                           Example: '[{"customFieldId":"uuid","value":{"string":"hello"}}]'
  --company-id <id>        Company id. Default: $SIMPLYPRINT_COMPANY_ID.
  --api-key <key>          API key. Default: $SIMPLYPRINT_API_KEY.
  --base-url <url>         API base URL. Default: $SIMPLYPRINT_BASE_URL or https://api.simplyprint.io.
  --files-base-url <url>   Files API base URL. Default: $SIMPLYPRINT_FILES_BASE_URL or https://files.simplyprint.io.
  -h, --help               Show this help.

On success, stdout contains one line per printer: JOB_ID=<n>
EOF
}

FILE=""
FILE_ID=""
QUEUE_ITEM_ID=""
FILESYSTEM=""
PRINTER_IDS=""
CUSTOM_FIELDS=""
COMPANY_ID="${SIMPLYPRINT_COMPANY_ID:-}"
API_KEY="${SIMPLYPRINT_API_KEY:-}"
BASE_URL="$(sp_default_base_url)"
FILES_BASE_URL="$(sp_default_files_base_url)"

while [ $# -gt 0 ]; do
  case "$1" in
    --file) FILE="${2:-}"; shift 2 ;;
    --file-id) FILE_ID="${2:-}"; shift 2 ;;
    --queue-item-id) QUEUE_ITEM_ID="${2:-}"; shift 2 ;;
    --filesystem) FILESYSTEM="${2:-}"; shift 2 ;;
    --printer-id) PRINTER_IDS="${2:-}"; shift 2 ;;
    --custom-fields) CUSTOM_FIELDS="${2:-}"; shift 2 ;;
    --company-id) COMPANY_ID="${2:-}"; shift 2 ;;
    --api-key) API_KEY="${2:-}"; shift 2 ;;
    --base-url) BASE_URL="${2:-}"; shift 2 ;;
    --files-base-url) FILES_BASE_URL="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) sp_die "unknown argument: $1" ;;
  esac
done

# Exactly one source.
SOURCES=0
[ -n "$FILE" ] && SOURCES=$((SOURCES+1))
[ -n "$FILE_ID" ] && SOURCES=$((SOURCES+1))
[ -n "$QUEUE_ITEM_ID" ] && SOURCES=$((SOURCES+1))
[ -n "$FILESYSTEM" ] && SOURCES=$((SOURCES+1))
if [ "$SOURCES" -ne 1 ]; then
  sp_die "pass exactly one of --file, --file-id, --queue-item-id, --filesystem"
fi

sp_require "--printer-id" "$PRINTER_IDS"
sp_require "--company-id (or SIMPLYPRINT_COMPANY_ID)" "$COMPANY_ID"
sp_require "--api-key (or SIMPLYPRINT_API_KEY)" "$API_KEY"

# Step 1 (optional): upload local file via files.simplyprint.io, capture hash.
if [ -n "$FILE" ]; then
  UPLOAD_ARGS=(--file "$FILE" --company-id "$COMPANY_ID" --api-key "$API_KEY" --base-url "$FILES_BASE_URL")
  UPLOAD_OUT="$(bash "${SCRIPT_DIR}/upload.sh" "${UPLOAD_ARGS[@]}")" || sp_die "upload step failed"
  FILE_ID="$(printf '%s' "$UPLOAD_OUT" | grep -oE '^FILE_ID=[A-Za-z0-9_-]+' | head -n1 | cut -d= -f2)"
  if [ -z "$FILE_ID" ]; then
    sp_die "upload step produced no FILE_ID on stdout"
  fi
fi

URL="${BASE_URL%/}/${COMPANY_ID}/printers/actions/CreateJob"

if [ -z "$CUSTOM_FIELDS" ]; then
  CUSTOM_FIELDS="[]"
fi

PRINTER_IDS_ESCAPED="$(printf '%s' "$PRINTER_IDS" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"

# Pick the right file-source key on the CreateJob body.
if [ -n "$FILE_ID" ]; then
  FILE_ID_ESCAPED="$(printf '%s' "$FILE_ID" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
  SOURCE_JSON="\"file_id\":\"${FILE_ID_ESCAPED}\""
  SOURCE_LOG="api file id ${FILE_ID}"
elif [ -n "$QUEUE_ITEM_ID" ]; then
  SOURCE_JSON="\"queue_file\":${QUEUE_ITEM_ID}"
  SOURCE_LOG="queue item ${QUEUE_ITEM_ID}"
else
  FS_ESCAPED="$(printf '%s' "$FILESYSTEM" | sed -e 's/\\/\\\\/g' -e 's/"/\\"/g')"
  SOURCE_JSON="\"filesystem\":\"${FS_ESCAPED}\""
  SOURCE_LOG="user-file uid ${FILESYSTEM}"
fi

PAYLOAD=$(printf '{"pid":"%s",%s,"custom_fields":%s}' \
  "$PRINTER_IDS_ESCAPED" "$SOURCE_JSON" "$CUSTOM_FIELDS")

sp_warn "Starting print on printer(s) ${PRINTER_IDS} using ${SOURCE_LOG}"

RESPONSE="$(curl --silent --show-error --write-out '\n__HTTP_STATUS__:%{http_code}' --location --max-time 120 \
  --request POST --url "$URL" \
  --header "X-API-Key: ${API_KEY}" \
  --header "Content-Type: application/json" \
  --data "$PAYLOAD" 2>&1)" || {
    sp_warn "$RESPONSE"
    sp_die "curl failed for POST ${URL}"
  }

STATUS="$(printf '%s' "$RESPONSE" | awk -F: '/^__HTTP_STATUS__:/{print $2}' | tail -n1)"
BODY="$(printf '%s' "$RESPONSE" | sed -e 's/__HTTP_STATUS__:[0-9]*$//')"

if [ -z "$STATUS" ] || [ "$STATUS" -lt 200 ] || [ "$STATUS" -ge 300 ]; then
  sp_warn "POST ${URL} -> HTTP ${STATUS:-unknown}"
  sp_warn "body: $(sp_truncate "$BODY" 500)"
  exit 1
fi

JOB_IDS="$(sp_parse_job_ids "$BODY")"

if [ -z "$JOB_IDS" ]; then
  sp_warn "CreateJob succeeded (HTTP ${STATUS}) but no job ids found in response."
  sp_warn "body: $(sp_truncate "$BODY" 500)"
  exit 1
fi

while IFS= read -r id; do
  [ -n "$id" ] && printf 'JOB_ID=%s\n' "$id"
done <<< "$JOB_IDS"

sp_warn "Print started."
