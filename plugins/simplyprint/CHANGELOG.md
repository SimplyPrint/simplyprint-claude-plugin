# Changelog

All notable changes to the SimplyPrint plugin for Claude Code.

## 1.1.1

Fixed:

- `start-print` no longer offers to print an STL or another unsliced model. It says the file must be sliced first.
- `start-print` starts prints with the `create_print_job` tool instead of the API helper, so SimplyPrint can hold back a printer whose last print is not marked as cleared. It asks the user before starting there.
- `farm-status` lists printers with a finished print on the bed apart from the ones that are ready.
- The privacy policy link, and which SimplyPrint addresses the plugin talks to.

## 1.1.0

Added:

- Helper scripts `scripts/upload.sh` and `scripts/upload.ps1` that upload a local file to SimplyPrint via the `files.simplyprint.io` API. Prints `FILE_ID=<hex-hash>` on stdout for use with `queue/AddItem` (`fileId`) or `printers/actions/CreateJob` (`file_id`).
- Helper scripts `scripts/print.sh` and `scripts/print.ps1` for the "upload + start print" flow in one call, with PRINT_JOB custom-field support.
- Shared helper libraries at `scripts/lib/common.sh` and `scripts/lib/common.ps1`.
- New skill `upload-file` — uploads a local file via the files API and returns the hex file id.
- New skill `start-print` — parses "print `<file|path>` on `<printer>` [with k=v,...]" and starts the job, uploading first if the source is local.
- Docs folder: `docs/env-vars.md`, `docs/helper-scripts.md`, `docs/troubleshooting.md`.

Changed:

- `queue-print` skill now accepts a local file path in addition to an existing SimplyPrint file. When given a local path, the helper uploads to `files.simplyprint.io` first, then `add_to_queue` is called with `fileId: <hash>`.
- Plugin README lists the full set of six skills and documents the new env-var setup for helper scripts.

Architecture notes:

- Integration uploads target `https://files.simplyprint.io/{company}/files/Upload` (NOT `api.simplyprint.io/.../files/Upload`). The api.simplyprint.io files-upload endpoint is reserved for panel and mobile-app clients. The files service returns a hex bucket-hash file id that `queue/AddItem` accepts as `fileId` and `printers/actions/CreateJob` accepts as `file_id`.
- Files API requires the Print Farm plan on the account.
- Auth header on helper scripts is `X-API-Key: <user-api-key>` (user-issued UUID API keys). OAuth Bearer tokens are handled by the MCP server separately; they do not flow through the helper scripts.
- Custom-field category and subCategory values passed to `custom_fields/SubmitValues` are **lowercase** (`print`, `print_queue`, `print_job`, `user_file`, `printer`, `filament`). The UI exposes title-cased names for readability but submits the lowercase value.

Requirements:

- Helper scripts read `SIMPLYPRINT_API_KEY`, `SIMPLYPRINT_COMPANY_ID`, optional `SIMPLYPRINT_BASE_URL`, and optional `SIMPLYPRINT_FILES_BASE_URL` from the environment.
- PowerShell scripts require PowerShell 7.0 or later.

## 1.0.0

Initial public release. MCP server wiring + four starter skills (`farm-status`, `pause-all`, `printer-detail`, `queue-print`).
