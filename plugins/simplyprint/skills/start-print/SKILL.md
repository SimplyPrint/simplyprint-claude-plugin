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

An idle printer can still hold its last print, and starting another one there can damage the printer. Call `get_farm_overview` and look for the printer under `awaiting_bed_clear`. If it is there, ask the user to look at the bed, and start only when they say it is clear. Never assume, and don't count on SimplyPrint to stop you.

The list goes by what is marked in SimplyPrint. It can't see the bed.

Steps:

1. Parse the request. Identify:
   - **Source** — exactly one of:
     - Local path (contains `/` or `\`, starts with `./`, `~`, or a drive letter). Check it against the table above first.
     - API file hex hash (64-hex from a prior upload).
     - Queue item id (numeric).
     - User-file UID (32-hex from the library) or name (resolve with `list_files`, `has_gcode: true`).
   - **Target printer(s)** by name or id. Resolve names via `list_printers`.
   - **Optional custom fields** (`with <k>=<v>, ...`). Resolve names with `list_custom_fields_for` (category `print`, subcategory `print_job`, lowercase). Build the backend array: `[{"customFieldId":"<uuid>","value":{"string":"PETG"}}]`.

2. Refuse up-front on printers that are offline, paused, or reporting an error. Show the error and ask what to do. Then call `get_farm_overview` and ask about every chosen printer under `awaiting_bed_clear`.

3. If the source is a local path, upload it with the helper and read `FILE_ID=<hex-hash>` from stdout:
   - macOS, Linux, Git Bash: `${CLAUDE_PLUGIN_ROOT}/scripts/upload.sh --file /path/to/bracket.gcode`
   - PowerShell 7+: `${CLAUDE_PLUGIN_ROOT}/scripts/upload.ps1 -File C:\parts\bracket.gcode`

4. Start with the `create_print_job` tool: `printer_id` (comma-separated for several) and exactly one of `file_id` (the uploaded hash), `queue_file` (queue item id) or `filesystem` (user-file UID), plus `custom_fields` if given.

   Use this tool, not `scripts/print.sh` or `print.ps1`. Those are for the user's own scripts.

5. If the answer says a printer did not start, name it and give the reason. If the reason is the bed, ask the user to look at it before you try again.

6. For each id in `jobIds`, call `get_print_job` to confirm the job started, and report printer name, job id and `https://simplyprint.io/panel/printers`.

If the upload helper exits non-zero, show the stderr verbatim. Do not retry automatically; the user probably needs to fix something (env vars, plan, file size).

If the user only asked to queue (not start now), defer to `queue-print` instead.
