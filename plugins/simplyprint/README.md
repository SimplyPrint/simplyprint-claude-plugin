# SimplyPrint plugin for Claude Code

Official SimplyPrint plugin for [Claude Code](https://claude.com/claude-code). Manage your 3D printer farm — printers, queue, files, filament — directly from your terminal through Claude.

## What it does

This plugin connects Claude Code to your SimplyPrint account via the [SimplyPrint MCP server](https://simplyprint.io/api/mcp). Once installed, you can ask Claude to:

- "What's printing right now?"
- "Pause all my printers — I need to swap filament"
- "Queue bracket.gcode on printer Voron-3"
- "Show me what's wrong with printer Bambu-7"
- "Cancel the print on Prusa-2 and home it"
- "List the last 10 jobs that failed"

The plugin bundles the SimplyPrint MCP server (so tools like `list_printers`, `pause_print`, `home_printer`, `send_gcode` etc. become available) plus starter skills for common workflows:

- `/simplyprint:farm-status` — status report of every printer
- `/simplyprint:printer-detail` — full detail for a single printer
- `/simplyprint:pause-all` — pause every active print at once
- `/simplyprint:queue-print` — add a file (local or remote) to the queue
- `/simplyprint:upload-file` — upload a local file to your SimplyPrint account
- `/simplyprint:start-print` — upload (if needed) a sliced file and start it right away

## Upload files from your machine

The MCP server cannot read files off your local disk, so `upload-file`, `start-print`, and the local-path branch of `queue-print` use small shell helpers that ship with the plugin. To use them, set two environment variables once:

```bash
export SIMPLYPRINT_API_KEY="abcdef12-3456-7890-abcd-ef1234567890"
export SIMPLYPRINT_COMPANY_ID="12345"
```

On Windows PowerShell 7+:

```powershell
[Environment]::SetEnvironmentVariable('SIMPLYPRINT_API_KEY', 'abcdef12-3456-7890-abcd-ef1234567890', 'User')
[Environment]::SetEnvironmentVariable('SIMPLYPRINT_COMPANY_ID', '12345', 'User')
```

Generate an API key under **Account settings > API keys** at [simplyprint.io/panel](https://simplyprint.io/panel). See [`docs/env-vars.md`](./docs/env-vars.md), [`docs/helper-scripts.md`](./docs/helper-scripts.md), and [`docs/troubleshooting.md`](./docs/troubleshooting.md) for more.

Everything else (listing printers, pausing, inspecting jobs, moving files, etc.) runs through the MCP server and uses OAuth, not the API key.

## Installation

```
/plugin marketplace add simplyprint/simplyprint-claude-plugin
/plugin install simplyprint@simplyprint
```

The first time the SimplyPrint MCP server runs, Claude will open a browser window for OAuth — log in to your SimplyPrint account and approve the scopes you want Claude to have. Tokens are cached locally; you only do this once.

## What scopes Claude will ask for

- `printers.read`, `printers.write`, `printers.actions` — read printer state, update settings, control prints
- `queue.read`, `queue.write` — view and modify the print queue
- `files.read` — list your uploaded files

You can grant a subset; the plugin still works with whatever scopes you approve.

## Requirements

- A [SimplyPrint](https://simplyprint.io) account
- Claude Code v1.0.33 or later

## Privacy

The plugin talks to SimplyPrint only: `simplyprint.io/api/mcp`, and `files.simplyprint.io` and `api.simplyprint.io` when a helper script uploads or prints a local file. No data is sent anywhere else. See the [SimplyPrint privacy policy](https://simplyprint.io/legal/privacy) for details on what SimplyPrint stores.

## Other AI platforms

The same SimplyPrint MCP server also works with:

- **Claude.ai** — add as a connector at `claude.ai/settings/connectors`
- **ChatGPT** — install the SimplyPrint app from the ChatGPT App Directory (coming soon)
- **Gemini CLI** — install via `gemini extensions install simplyprint`
- **Cursor, Windsurf, Zed, etc.** — any client that supports remote HTTP MCP servers

If you want SimplyPrint working in another AI tool, just point its MCP client at `https://simplyprint.io/api/mcp` and authenticate with OAuth.

## Support

- Issues with the plugin: [github.com/simplyprint/simplyprint-claude-plugin/issues](https://github.com/simplyprint/simplyprint-claude-plugin/issues)
- Issues with SimplyPrint itself: [help.simplyprint.io](https://help.simplyprint.io) or `contact@simplyprint.io`

## License

MIT
