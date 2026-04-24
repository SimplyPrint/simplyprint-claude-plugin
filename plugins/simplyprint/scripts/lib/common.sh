#!/usr/bin/env bash
# Shared helpers for simplyprint-claude-plugin bash scripts.
# Source this file from other scripts: `. "$(dirname "$0")/lib/common.sh"`

set -euo pipefail

sp_die() {
  echo "error: $*" 1>&2
  exit 1
}

sp_warn() {
  echo "$*" 1>&2
}

sp_default_base_url() {
  if [ -n "${SIMPLYPRINT_BASE_URL:-}" ]; then
    printf '%s' "$SIMPLYPRINT_BASE_URL"
  else
    printf '%s' "https://api.simplyprint.io"
  fi
}

sp_default_files_base_url() {
  if [ -n "${SIMPLYPRINT_FILES_BASE_URL:-}" ]; then
    printf '%s' "$SIMPLYPRINT_FILES_BASE_URL"
  else
    printf '%s' "https://files.simplyprint.io"
  fi
}

sp_require() {
  local name="$1"
  local value="$2"
  if [ -z "$value" ]; then
    sp_die "missing required argument: $name"
  fi
}

sp_require_file() {
  local path="$1"
  if [ ! -f "$path" ]; then
    sp_die "file not found: $path"
  fi
}

# Extract the file id from a files.simplyprint.io Upload response.
# Response shape: {"status":true,"file":{"id":"<hex>","name":"...","size":N}}
# Also tolerates top-level {"file_id"}, {"fileId"}, or {"id"} for defensive
# robustness against future API tweaks.
sp_parse_files_api_id() {
  local body="$1"
  # Preferred: {"file":{"id":"..."}} — pull the value after "file":{...,"id":"...".
  local match
  match=$(printf '%s' "$body" | grep -oE '"file"[[:space:]]*:[[:space:]]*\{[^}]*"id"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' | head -n1 || true)
  if [ -n "$match" ]; then
    printf '%s' "$match" | grep -oE '"id"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' | head -n1 | sed -e 's/.*"id"[[:space:]]*:[[:space:]]*"//' -e 's/"$//'
    return
  fi
  # Fallback: top-level id keys.
  match=$(printf '%s' "$body" | grep -oE '"(file_?[Ii]d|id)"[[:space:]]*:[[:space:]]*("[A-Za-z0-9_-]+"|[0-9]+)' | head -n1 || true)
  if [ -n "$match" ]; then
    local value="${match#*:}"
    value="$(printf '%s' "$value" | sed -e 's/^[[:space:]]*//' -e 's/^"//' -e 's/"$//')"
    printf '%s' "$value"
  fi
}

# Extract the integer queue-item id returned by /queue/AddItem.
# Accepts "created_id", "queue_item_id", or "id" keys. Prints id to stdout.
sp_parse_queue_item_id() {
  local body="$1"
  local id
  id=$(printf '%s' "$body" | grep -oE '"(created_id|queue_item_id|queueItemId|id)"[[:space:]]*:[[:space:]]*[0-9]+' | head -n1 | grep -oE '[0-9]+$' || true)
  printf '%s' "$id"
}

# Extract an integer job id from a JSON blob. Accepts "id", "job_id", or "jobId".
sp_parse_job_id() {
  local body="$1"
  local id
  id=$(printf '%s' "$body" | grep -oE '"(job_?[Ii]d|id)"[[:space:]]*:[[:space:]]*[0-9]+' | head -n1 | grep -oE '[0-9]+$' || true)
  printf '%s' "$id"
}

# Extract all integer job ids from a JSON blob (for multi-printer CreateJob responses).
sp_parse_job_ids() {
  local body="$1"
  printf '%s' "$body" | grep -oE '"(job_?[Ii]d|id)"[[:space:]]*:[[:space:]]*[0-9]+' | grep -oE '[0-9]+$' || true
}

sp_truncate() {
  local s="$1"
  local n="${2:-500}"
  printf '%s' "${s:0:$n}"
}
