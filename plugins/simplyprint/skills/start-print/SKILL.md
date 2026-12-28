---
description: Start printing a sliced file (G-code or a sliced 3MF) on one or more SimplyPrint printers, uploading it first if it is local
---

# Start a print

Use this when the user wants to kick off a print right now, not just queue it. Handles:

- Local file: `bracket.gcode on Voron-3`
- Existing API file id (hex hash)
- Existing queue item id
- Existing user-file UID (from the library)

## Only sliced files can print

A printer runs G-code. A model has to be sliced for that printer first, and this plugin cannot slice.

| File | Can it print? |
| :--- | :--- |
| `.gcode`, `.gco`, `.bgcode` | Yes, on the printer model it was sliced for |
| `.gcode.3mf` | Yes, on the printer model it was sliced for |
| `.3mf` | Only if it holds G-code. Check a local one: `unzip -l file.3mf \| grep -i "\.gcode$"`. No match means it is a model |
| `.stl`, `.obj`, `.step`, `.stp` | **No.** Never upload one to start a print |

For a file already in SimplyPrint, `list_files` with `has_gcode: true` lists only the ones that can print.

If the file is a model, stop. Say that it must be sliced first, in the SimplyPrint slicer (`https://simplyprint.io/panel/slicer`) or in the user's own, and start nothing.

## Never print onto a full bed

An idle printer can still hold its last print. Look at `awaitingBedClear` in `list_printers`, or the `awaiting_bed_clear` bucket of `get_farm_overview`. If the bed is not clear, ask the user to look at it. Never assume.

Steps:

1. Parse the request. Identify:
   - **Source** — exactly one of:
     - Local path (contains `/` or `\`, starts with `./`, `~`, or a drive letter). Check it against the table above first.
     - API file hex hash (64-hex from a prior upload).
     - Queue item id (numeric).
     - User-file UID (32-hex from the library) or name (resolve with `list_files`, `has_gcode: true`).
   - **Target printer(s)** by name or id. Resolve names via `list_printers`.
   - **Optional custom fields** (`with <k>=<v>, ...`). Resolve names with `list_custom_fields_for` (category `print`, subcategory `print_job`, lowercase). Build the backend array: `[{"customFieldId":"<uuid>","value":{"string":"PETG"}}]`.

2. Refuse up-front on printers that are offline, paused, or reporting an error. Show the error and ask what to do. Ask about every bed that is not clear.

3. If the source is a local path, upload it with the helper and read `FILE_ID=<hex-hash>` from stdout:
   - macOS, Linux, Git Bash: `${CLAUDE_PLUGIN_ROOT}/scripts/upload.sh --file /path/to/bracket.gcode`
   - PowerShell 7+: `${CLAUDE_PLUGIN_ROOT}/scripts/upload.ps1 -File C:\parts\bracket.gcode`

4. Start with the `create_print_job` tool: `printer_id` (comma-separated for several) and exactly one of `file_id` (the uploaded hash), `queue_file` (queue item id) or `filesystem` (user-file UID), plus `custom_fields` if given.

   Use this tool, not `scripts/print.sh` or `print.ps1`: only starts through the tool are held back on a bed that is not marked as cleared. That catches mistakes. It can't see the bed, and it relies on you to ask.

5. If the answer has `held_back`, those printers did not start because their bed is not marked as cleared. Name them, and ask the user to look. Only when the user says a bed is clear, call the tool again for that printer with `confirmed_clear_beds: [{"printer_id": <id>, "job_id": <job_id from held_back>}]`. That is about this one print: ask again next time.

6. For each id in `jobIds`, call `get_print_job` to confirm the job started, and report printer name, job id and `https://simplyprint.io/panel/printers`.

If the upload helper exits non-zero, show the stderr verbatim. Do not retry automatically; the user probably needs to fix something (env vars, plan, file size).

If the user only asked to queue (not start now), defer to `queue-print` instead.
