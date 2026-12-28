# Helper scripts

Two shell helpers ship with this plugin to bridge the gap between your local filesystem and SimplyPrint. MCP tools cannot read files off your disk, so anything that uploads a real file calls one of these.

Both helpers live under `${CLAUDE_PLUGIN_ROOT}/scripts/`. Claude Code sets `CLAUDE_PLUGIN_ROOT` automatically when a skill is invoked.

## The two domains

SimplyPrint serves two related but distinct APIs:

- **`https://api.simplyprint.io`** — the main API for reading state, managing the queue, starting prints, assigning filament, etc.
- **`https://files.simplyprint.io`** — a dedicated file-upload service. Integration uploads happen here. The upload returns a hex bucket hash which you then pass back to the main API as `fileId` (on `queue/AddItem`) or `file_id` (on `printers/actions/CreateJob`).

The panel-facing `/files/Upload` on the main API is reserved for browser panel sessions and the mobile app; integrations cannot use it. The files API is the correct path.

Uploads require the Print Farm plan on the account.

## upload.sh / upload.ps1

Uploads a local file to `files.simplyprint.io` and prints the API file id.

**Stdout contract**: on success, exactly one line: `FILE_ID=<hex-hash>`. Everything else goes to stderr. Non-zero exit on failure.

### Bash

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/upload.sh \
  --file ./widget.gcode \
  [--company-id 12345] \
  [--api-key <your-api-key>] \
  [--base-url https://files.simplyprint.io]
```

### PowerShell 7+

```powershell
& "$env:CLAUDE_PLUGIN_ROOT/scripts/upload.ps1" `
  -File .\widget.gcode `
  [-CompanyId 12345] `
  [-ApiKey <your-api-key>] `
  [-BaseUrl https://files.simplyprint.io]
```

If `--company-id` / `--api-key` are omitted, the helper falls back to `SIMPLYPRINT_COMPANY_ID` and `SIMPLYPRINT_API_KEY`. See `env-vars.md`.

The returned hex hash can be passed to:

- **queue/AddItem**: body field `fileId` (hash). Also set `group` for the queue group.
- **printers/actions/CreateJob**: body field `file_id` (hash), alongside `pid` (printer ids).

## print.sh / print.ps1

Uploads (optional) and starts a print on one or more printers in a single call. The file must be sliced: G-code, or a 3MF with G-code in it.

For your own scripts. It uses the public API, which does not check whether the bed is clear, so the skills start prints with the `create_print_job` tool instead.

**Stdout contract**: one `JOB_ID=<n>` line per printer. Non-zero exit on failure.

### Bash

```bash
# From a local file: uploads via files.simplyprint.io, then starts.
${CLAUDE_PLUGIN_ROOT}/scripts/print.sh \
  --file ./widget.gcode \
  --printer-id 7,12 \
  [--custom-fields '[{"customFieldId":"uuid","value":{"string":"PETG"}}]']

# From an API file id (previously uploaded):
${CLAUDE_PLUGIN_ROOT}/scripts/print.sh \
  --file-id 58b29be2f984b41afe845d2ad31d7983a158d8747f6fbc2d77db2ca98e1b497f \
  --printer-id 7

# From an existing queue item (most common flow):
${CLAUDE_PLUGIN_ROOT}/scripts/print.sh \
  --queue-item-id 430499 \
  --printer-id 7

# From a user-file UID already in the library:
${CLAUDE_PLUGIN_ROOT}/scripts/print.sh \
  --filesystem efab6f779ab940ada49631c1dcbda8b0 \
  --printer-id 7
```

### PowerShell 7+

```powershell
& "$env:CLAUDE_PLUGIN_ROOT/scripts/print.ps1" `
  -File .\widget.gcode `
  -PrinterId '7,12' `
  -CustomFields '[{"customFieldId":"uuid","value":{"string":"PETG"}}]'
```

Exactly one of `-File`, `-FileId`, `-QueueItemId`, or `-Filesystem` must be passed. Multiple printer ids go as a comma-separated string; the backend accepts that format directly.

## Custom fields payload

`custom_fields` is an array of backend submissions. Each element has `customFieldId` (the string UUID `fieldId`, not the numeric row id) and `value`, a one-of: `{string}`, `{number}`, `{boolean}`, `{date}`, or `{options}`.

Example:

```json
[
  {"customFieldId": "7d4e-...", "value": {"string": "PETG"}},
  {"customFieldId": "1a2b-...", "value": {"number": 215}}
]
```

Pass it as a single-quoted JSON argument so your shell doesn't eat the double quotes.

`--custom-fields` on `print.sh` lands on the started print job (PRINT_JOB scope).

## Implementation details

- Bash scripts depend only on `curl`. No `jq` required.
- PowerShell scripts target 7+ and use `Invoke-RestMethod -Form` for multipart uploads.
- Upload target: `POST ${FILES_BASE_URL}/${COMPANY_ID}/files/Upload` (multipart).
- Print target: `POST ${BASE_URL}/${COMPANY_ID}/printers/actions/CreateJob` (JSON).
- Auth header: `X-API-Key: <your-api-key>`. User-issued API keys only.
- Env vars: `SIMPLYPRINT_BASE_URL` overrides the main API; `SIMPLYPRINT_FILES_BASE_URL` overrides the files service.
