#!/usr/bin/env bash
# Upload a local file to SimplyPrint via the public file-upload API
# (https://files.simplyprint.io). Returns the API file id as a hex hash.
#
# On success, prints exactly one line to stdout: FILE_ID=<hex-hash>
# All human-readable output and errors go to stderr.
#
# The returned id can be passed as `fileId` to queue/AddItem or `file_id` to
# printers/actions/CreateJob (see print.sh).
#
# Uploads are files-API tier; requires the Print Farm plan on the account.
#
# Usage:
#   upload.sh --file <path>
#             [--company-id <id>] [--api-key <key>] [--base-url <url>]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=lib/common.sh
. "${SCRIPT_DIR}/lib/common.sh"

usage() {
  cat 1>&2 <<'EOF'
Usage: upload.sh --file <path> [options]

Required:
  --file <path>            Local file to upload (<=100 MB per part).

Options:
  --company-id <id>        Company id. Default: $SIMPLYPRINT_COMPANY_ID.
  --api-key <key>          API key. Default: $SIMPLYPRINT_API_KEY.
  --base-url <url>         Override the files-API base URL.
                           Default: $SIMPLYPRINT_FILES_BASE_URL or https://files.simplyprint.io.
  -h, --help               Show this help.

On success, stdout contains exactly: FILE_ID=<hex-hash>

The file id returned is a 64-hex-character bucket hash usable in:
  queue/AddItem              body field: fileId
  printers/actions/CreateJob body field: file_id
EOF
}

FILE=""
COMPANY_ID="${SIMPLYPRINT_COMPANY_ID:-}"
API_KEY="${SIMPLYPRINT_API_KEY:-}"
BASE_URL="$(sp_default_files_base_url)"

while [ $# -gt 0 ]; do
  case "$1" in
    --file) FILE="${2:-}"; shift 2 ;;
    --company-id) COMPANY_ID="${2:-}"; shift 2 ;;
    --api-key) API_KEY="${2:-}"; shift 2 ;;
    --base-url) BASE_URL="${2:-}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) sp_die "unknown argument: $1" ;;
  esac
done

sp_require "--file" "$FILE"
sp_require "--company-id (or SIMPLYPRINT_COMPANY_ID)" "$COMPANY_ID"
sp_require "--api-key (or SIMPLYPRINT_API_KEY)" "$API_KEY"
sp_require_file "$FILE"

URL="${BASE_URL%/}/${COMPANY_ID}/files/Upload"

sp_warn "Uploading $(basename "$FILE") to ${URL}"

RESPONSE="$(curl --silent --show-error --write-out '\n__HTTP_STATUS__:%{http_code}' --location --max-time 600 \
  --request POST --url "$URL" \
  --header "X-API-Key: ${API_KEY}" \
  --header 'accept: application/json' \
  --form "file=@${FILE}" 2>&1)" || {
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

FILE_ID="$(sp_parse_files_api_id "$BODY")"

if [ -z "$FILE_ID" ]; then
  sp_warn "upload succeeded (HTTP ${STATUS}) but no file id found in response."
  sp_warn "body: $(sp_truncate "$BODY" 500)"
  exit 1
fi

sp_warn "Upload ok: file id ${FILE_ID}"
printf 'FILE_ID=%s\n' "$FILE_ID"
