# Troubleshooting

Short list of the things that go wrong most often, and how to fix them.

## Plugin won't load

Symptoms: `/plugin install simplyprint@simplyprint` succeeds but `/help` doesn't list any `simplyprint:` skills.

- Reload: `/reload-plugins`, or restart Claude Code.
- Check Claude Code version: requires v1.0.33 or later.
- Confirm the marketplace was added: `/plugin marketplace list` should show `simplyprint`.
- Re-add if needed: `/plugin marketplace remove simplyprint` then `/plugin marketplace add simplyprint/simplyprint-claude-plugin`.

## MCP OAuth flow never starts

Symptoms: asking Claude about printers answers with "I don't have access" and no browser window opens.

- Trigger a tool call explicitly: "list my SimplyPrint printers". The OAuth flow runs lazily on the first tool invocation.
- If the browser opens to a SimplyPrint login and fails, clear cookies for `simplyprint.io` and try again.
- Check the MCP declaration is intact at `plugins/simplyprint/.mcp.json` (should point to `https://simplyprint.io/api/mcp`).

## Upload returns 401 Unauthorized

Symptoms: `upload.sh` / `upload.ps1` exits non-zero with `HTTP 401`.

- The API key in `SIMPLYPRINT_API_KEY` is wrong, revoked, or belongs to a different account than `SIMPLYPRINT_COMPANY_ID`.
- Regenerate a key at `simplyprint.io/panel` under **Account settings > API keys** and re-export.
- Confirm the key has the `files.write` scope.

## Upload returns 403 Forbidden

- Your API key does not have permission to upload to the requested folder, or the company id is wrong.
- Check `SIMPLYPRINT_COMPANY_ID` matches the account where the key was generated.
- If you passed `--folder`, ensure the folder belongs to that company.

## Upload returns 413 Payload Too Large

- The file is too large for your current SimplyPrint plan. Check plan limits in **Account settings > Billing**.

## CreateJob returns "Printer is offline" or "Printer busy"

- Expected when the target printer isn't reachable or is already printing. Run `get_printer <id>` to see why.
- Use `queue-print` instead of `start-print` when you want the job to wait its turn.

## "Cannot upload files in this context"

- You're calling `api.simplyprint.io/.../files/Upload` directly (or an old version of a helper script is). That endpoint is reserved for the SimplyPrint web panel and mobile-app clients — API-key and OAuth integrations can't use it.
- Use `upload.sh` / `upload.ps1` from this plugin; they upload via `https://files.simplyprint.io/{company}/files/Upload` (the integration-reachable path).
- The files API requires the Print Farm plan on the account.

## Custom field id errors

- `customFieldId` must be the **string UUID** returned by `list_custom_fields` as `fieldId`, not the numeric `id` column.
- The field must be in the right category for the endpoint:
  - `add_to_queue` / `queue-print` / `upload-file` → `PRINT:PRINT_QUEUE`
  - `start-print` → `PRINT:PRINT_JOB`
  - For `custom_fields/SubmitValues` (the "Set Custom Field Values" path), category and subCategory must be **lowercase strings** (`print`, `print_queue`, `print_job`, `user_file`, `printer`, `filament`). Uppercase variants fail with "Invalid enum value specified!".

## OAuth-based dropdowns show "requires API key"

- Reading custom-field definitions over OAuth is temporarily disabled on the backend. Either use an API-key credential, or list the fields once with `list_custom_fields` and hand-edit the id into your request.
- This is a known backend limitation being tracked for a fix.

## PowerShell: "Invoke-RestMethod: The parameter '-Form' was not recognized"

- Your PowerShell is older than 7.0. The helper scripts declare `#Requires -Version 7.0`. Install PowerShell 7 from [microsoft.com/powershell](https://learn.microsoft.com/powershell/) and re-run from `pwsh`, not `powershell`.

## Still stuck

- Plugin issues: [github.com/simplyprint/simplyprint-claude-plugin/issues](https://github.com/simplyprint/simplyprint-claude-plugin/issues).
- SimplyPrint account issues: [help.simplyprint.io](https://help.simplyprint.io) or `contact@simplyprint.io`.
