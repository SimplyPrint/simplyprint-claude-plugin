# Environment variables

The SimplyPrint plugin for Claude Code reads three environment variables when running helper scripts that upload local files or start prints. The MCP server itself uses OAuth and does not need these; they are only for the shell helpers (`upload.sh`, `print.sh` and their PowerShell equivalents).

## Variables

| Name | Required | Description |
|------|----------|-------------|
| `SIMPLYPRINT_API_KEY` | yes | Personal API key (UUID format). Generate one under **Account settings > API keys** at [simplyprint.io/panel](https://simplyprint.io/panel). Treat it like a password. This is NOT an OAuth Bearer token — OAuth is handled by the MCP server separately. |
| `SIMPLYPRINT_COMPANY_ID` | yes | Numeric id of the SimplyPrint account (company / organization) the key belongs to. Find it in the URL when you are on the panel, or in **Account settings**. |
| `SIMPLYPRINT_BASE_URL` | no | Override the main API base URL. Default: `https://api.simplyprint.io`. Use this for test instances (e.g. `https://test.simplyprint.io/api`). |
| `SIMPLYPRINT_FILES_BASE_URL` | no | Override the files API base URL used for uploads. Default: `https://files.simplyprint.io`. There is no environment-specific files domain; test and production both resolve through the same service. |

## Setting them

### macOS / Linux / Git Bash

Add to `~/.bashrc`, `~/.zshrc`, or equivalent:

```bash
export SIMPLYPRINT_API_KEY="abcdef12-3456-7890-abcd-ef1234567890"
export SIMPLYPRINT_COMPANY_ID="12345"
```

Reload the shell (`source ~/.zshrc`) or open a new terminal before using Claude Code.

### Windows PowerShell 7+

Set them user-wide (persists across sessions):

```powershell
[Environment]::SetEnvironmentVariable('SIMPLYPRINT_API_KEY', 'abcdef12-3456-7890-abcd-ef1234567890', 'User')
[Environment]::SetEnvironmentVariable('SIMPLYPRINT_COMPANY_ID', '12345', 'User')
```

Close and reopen your terminal after setting them.

## Verifying

Run the upload helper with `--help` to confirm PowerShell or bash can see the variables:

```bash
${CLAUDE_PLUGIN_ROOT}/scripts/upload.sh --help
```

If the helper complains about a missing API key or company id when you run it for real, double-check the variables are exported in the same shell Claude Code is running from.

## Do not

- Commit the key to git.
- Paste the key into a chat with Claude. The helper reads it from the environment; Claude does not need to see it.
- Share the key between users. Each teammate should generate their own.
