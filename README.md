# codex.nvim

Neovim editor-context bridge for terminal-based Codex workflows.

## What It Does

- automatic editor context injection for current file, selection, or cursor neighborhood
- dedicated context pane that tracks only the current file and selected line range
- external context publishing for the separate `codex-nvim-context-mcp` bridge

## Requirements

- Neovim 0.10+
- terminal `codex`
- separate `codex-nvim-context-mcp` bridge

## Setup

### lazy.nvim

```lua
{
  "s-maeta/codex.nvim",
  config = function()
    require("codex").setup({
      auto_context = {
        enabled = true,
        include_current_file = true,
        include_selection = true,
        include_cursor_context = true,
        cursor_context_lines = 12,
      },
      external_context = {
        enabled = true,
        endpoint = "http://127.0.0.1:8765/session/update",
        session_name = "default",
        publish_debounce_ms = 120,
      },
    })
  end,
}
```

### Manual Setup

```lua
require("codex").setup({
  auto_context = {
    enabled = true,
    include_current_file = true,
    include_selection = true,
    include_cursor_context = true,
    cursor_context_lines = 12,
  },
  external_context = {
    enabled = false,
    endpoint = "http://127.0.0.1:8765/session/update",
    session_name = "default",
    publish_debounce_ms = 120,
  },
})
```

## Commands

- `:CodexContextOpen`
- `:CodexContextClose`
- `:CodexContextToggle`
- `:CodexContextEnable`
- `:CodexContextDisable`
- `:CodexOpen`
- `:CodexClose`
- `:CodexToggle`

When `auto_context.enabled = true`, `codex.nvim` tracks the current source window with autocmds and shows the active context in the right-side `Context` pane.
It displays and sends only the current file plus either the selected line range or the cursor-nearby line range.

Recommended usage:
- use terminal `codex` for chat and execution
- keep `codex.nvim` open only as an editor-context bridge
- let external Codex read the current file/line range via `codex-nvim-context-mcp`

## External MCP

A separate project should be used for the MCP bridge:
- package name: `codex-nvim-context-mcp`
- repository: `https://github.com/s-maeta/codex-nvim-context-mcp`
- local development: path to your local checkout of that project

Enable `external_context.enabled = true` in `codex.nvim` to publish the current editor context to the local MCP bridge.

Recommended Codex config after publishing:

```toml
[mcp_servers.codex-nvim]
command = "npx"
args = ["-y", "codex-nvim-context-mcp"]
startup_timeout_sec = 60
```

Recommended local-development config before publishing:

```toml
[mcp_servers.codex-nvim]
command = "/absolute/path/to/node"
args = ["/absolute/path/to/codex-nvim-context-mcp/server.mjs"]
startup_timeout_sec = 60
```

The published plugin itself is MIT-licensed. Keep the MCP bridge project alongside it as a separate package/repo.

## Smoke Test

1. Start `codex-nvim-context-mcp`
2. Enable `external_context.enabled = true`
3. Open a file in Neovim
4. Move the cursor or make a visual selection
5. Run `:CodexContextOpen`
6. Confirm the right-side pane shows the current file and line range
7. Start terminal `codex` and call `get_active_editor_context`

## Privacy Notes

- `external_context` is disabled by default
- `codex.nvim` publishes only to a local HTTP endpoint that you configure
- the separate MCP bridge may expose selection text or cursor-context text when its tools are called
