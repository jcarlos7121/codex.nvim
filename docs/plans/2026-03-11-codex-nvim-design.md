# codex.nvim Design

## Overview

A lightweight Neovim plugin that opens OpenAI's Codex CLI in a native terminal side split with one-way context sending (visual selection and file paths).

## Architecture

Four Lua modules, minimal abstraction:

```
lua/codex/
├── init.lua          -- Setup, commands, public API
├── config.lua        -- Config defaults + validation
├── terminal.lua      -- Native terminal management (open/close/toggle/focus)
└── context.lua       -- Send visual selection or file path to terminal
plugin/
└── codex.lua         -- Plugin entry point + load guard
```

## Configuration

```lua
require("codex").setup({
  terminal_cmd = "codex",         -- CLI binary path
  split_side = "right",           -- right/left/bottom/top
  split_width_percentage = 40,    -- % of screen width
  auto_close = true,              -- close terminal when process exits
})
```

## Commands

| Command        | Description                              |
|----------------|------------------------------------------|
| `:Codex`       | Toggle terminal visibility               |
| `:CodexOpen`   | Open terminal (if not already open)      |
| `:CodexClose`  | Close terminal                           |
| `:CodexFocus`  | Focus the Codex terminal window          |
| `:CodexSend`   | Send visual selection text to terminal   |
| `:CodexSendFile` | Send current file path to terminal     |

## Context Sending

- **`:CodexSend`** (visual mode): Captures selected text via `vim.fn.getregion()`, writes to terminal job via `vim.api.nvim_chan_send(jobid, text)`.
- **`:CodexSendFile`**: Sends current buffer's absolute file path to terminal stdin.

## Terminal Management

- Uses native Neovim `:terminal` in a vertical/horizontal split.
- Tracks `bufnr`, `winid`, `jobid` for the terminal instance.
- Toggle: if open and visible, hide window; if hidden buffer exists, re-open window; if no buffer, create new terminal.
- Focus: switch cursor to terminal window if visible; open if not.
- Auto-close: optional `TermClose` autocmd to clean up buffer on process exit.

## Out of Scope (v1)

- No MCP/WebSocket server
- No bidirectional communication
- No file tree integration
- No diff viewer
- No selection tracking/broadcasting
- No multiple terminal provider support
