# codex.nvim Implementation Plan

> **For Claude:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Build a Neovim plugin that opens OpenAI's Codex CLI in a native terminal side split with one-way context sending (visual selection + file paths).

**Architecture:** Five files total. `plugin/codex.lua` is the entry point that calls `require("codex").setup()`. `lua/codex/config.lua` handles defaults and validation. `lua/codex/terminal.lua` manages the native terminal lifecycle (open/close/toggle/focus). `lua/codex/context.lua` handles sending text and file paths to the terminal's stdin. `lua/codex/init.lua` wires everything together and registers user commands.

**Tech Stack:** Lua, Neovim API (`vim.api`, `vim.fn`, `vim.loop`), native `:terminal`

---

### Task 1: Plugin entry point and config module

**Files:**
- Create: `plugin/codex.lua`
- Create: `lua/codex/config.lua`

**Step 1: Create config module with defaults and validation**

```lua
-- lua/codex/config.lua
local M = {}

M.defaults = {
  terminal_cmd = "codex",
  split_side = "right",
  split_width_percentage = 40,
  auto_close = true,
}

function M.setup(opts)
  local config = vim.tbl_deep_extend("force", {}, M.defaults, opts or {})

  local valid_sides = { right = true, left = true, bottom = true, top = true }
  if not valid_sides[config.split_side] then
    vim.notify("[codex.nvim] Invalid split_side: " .. tostring(config.split_side) .. ". Using 'right'.", vim.log.levels.WARN)
    config.split_side = "right"
  end

  local pct = config.split_width_percentage
  if type(pct) ~= "number" or pct < 10 or pct > 90 then
    vim.notify("[codex.nvim] Invalid split_width_percentage: " .. tostring(pct) .. ". Using 40.", vim.log.levels.WARN)
    config.split_width_percentage = 40
  end

  return config
end

return M
```

**Step 2: Create plugin entry point**

```lua
-- plugin/codex.lua
if vim.g.loaded_codex then
  return
end
vim.g.loaded_codex = true
```

**Step 3: Verify plugin loads in Neovim**

Run: `nvim --headless -c "set rtp+=." -c "lua print(vim.g.loaded_codex)" -c "qa" 2>&1`
Expected: Output includes `true`

**Step 4: Commit**

```bash
git add plugin/codex.lua lua/codex/config.lua
git commit -m "feat: add plugin entry point and config module"
```

---

### Task 2: Terminal management module

**Files:**
- Create: `lua/codex/terminal.lua`

**Step 1: Create terminal module**

```lua
-- lua/codex/terminal.lua
local M = {}

local state = {
  bufnr = nil,
  winid = nil,
  jobid = nil,
}

local config = nil

function M.setup(cfg)
  config = cfg
end

local function is_buf_valid()
  return state.bufnr and vim.api.nvim_buf_is_valid(state.bufnr)
end

local function is_win_valid()
  return state.winid and vim.api.nvim_win_is_valid(state.winid)
end

local function calc_size()
  local pct = config.split_width_percentage / 100
  local side = config.split_side
  if side == "right" or side == "left" then
    return math.floor(vim.o.columns * pct)
  else
    return math.floor(vim.o.lines * pct)
  end
end

local function create_split()
  local size = calc_size()
  local side = config.split_side
  local cmd
  if side == "right" then
    cmd = "botright " .. size .. "vsplit"
  elseif side == "left" then
    cmd = "topleft " .. size .. "vsplit"
  elseif side == "bottom" then
    cmd = "botright " .. size .. "split"
  elseif side == "top" then
    cmd = "topleft " .. size .. "split"
  end
  vim.cmd(cmd)
  return vim.api.nvim_get_current_win()
end

function M.open()
  if is_win_valid() then
    vim.api.nvim_set_current_win(state.winid)
    return
  end

  if is_buf_valid() then
    local win = create_split()
    vim.api.nvim_win_set_buf(win, state.bufnr)
    state.winid = win
    vim.cmd("startinsert")
    return
  end

  local win = create_split()
  local terminal_cmd = config.terminal_cmd
  state.jobid = vim.fn.termopen(terminal_cmd, {
    on_exit = function(_, exit_code, _)
      if config.auto_close and is_buf_valid() then
        vim.schedule(function()
          if is_win_valid() then
            vim.api.nvim_win_close(state.winid, true)
          end
          if is_buf_valid() then
            vim.api.nvim_buf_delete(state.bufnr, { force = true })
          end
          state.bufnr = nil
          state.winid = nil
          state.jobid = nil
        end)
      end
    end,
  })
  state.bufnr = vim.api.nvim_get_current_buf()
  state.winid = win
  vim.cmd("startinsert")
end

function M.close()
  if is_win_valid() then
    vim.api.nvim_win_close(state.winid, true)
    state.winid = nil
  end
end

function M.toggle()
  if is_win_valid() then
    M.close()
  else
    M.open()
  end
end

function M.focus()
  if is_win_valid() then
    vim.api.nvim_set_current_win(state.winid)
    vim.cmd("startinsert")
  else
    M.open()
  end
end

function M.get_jobid()
  return state.jobid
end

function M.is_open()
  return is_win_valid()
end

return M
```

**Step 2: Smoke test terminal module manually**

Run: `nvim --headless -c "set rtp+=." -c "lua local t = require('codex.terminal'); t.setup({terminal_cmd='echo hello', split_side='right', split_width_percentage=40, auto_close=true}); print('terminal module loaded')" -c "qa" 2>&1`
Expected: Output includes `terminal module loaded`

**Step 3: Commit**

```bash
git add lua/codex/terminal.lua
git commit -m "feat: add terminal management module with open/close/toggle/focus"
```

---

### Task 3: Context sending module

**Files:**
- Create: `lua/codex/context.lua`

**Step 1: Create context module**

```lua
-- lua/codex/context.lua
local M = {}

local terminal = nil

function M.setup(terminal_module)
  terminal = terminal_module
end

function M.send_visual_selection()
  local jobid = terminal.get_jobid()
  if not jobid then
    vim.notify("[codex.nvim] No Codex terminal running.", vim.log.levels.WARN)
    return
  end

  local mode = vim.fn.mode()
  if mode ~= "v" and mode ~= "V" and mode ~= "\22" then
    vim.notify("[codex.nvim] No visual selection active.", vim.log.levels.WARN)
    return
  end

  local start_pos = vim.fn.getpos("v")
  local end_pos = vim.fn.getpos(".")
  local lines = vim.fn.getregion(start_pos, end_pos, { type = mode })

  if #lines == 0 then
    vim.notify("[codex.nvim] Empty selection.", vim.log.levels.WARN)
    return
  end

  local text = table.concat(lines, "\n")
  vim.api.nvim_chan_send(jobid, text)

  vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
end

function M.send_file_path()
  local jobid = terminal.get_jobid()
  if not jobid then
    vim.notify("[codex.nvim] No Codex terminal running.", vim.log.levels.WARN)
    return
  end

  local filepath = vim.fn.expand("%:p")
  if filepath == "" then
    vim.notify("[codex.nvim] No file in current buffer.", vim.log.levels.WARN)
    return
  end

  vim.api.nvim_chan_send(jobid, filepath)
end

return M
```

**Step 2: Smoke test context module loads**

Run: `nvim --headless -c "set rtp+=." -c "lua local c = require('codex.context'); print('context module loaded')" -c "qa" 2>&1`
Expected: Output includes `context module loaded`

**Step 3: Commit**

```bash
git add lua/codex/context.lua
git commit -m "feat: add context module for sending selections and file paths"
```

---

### Task 4: Main init module — wiring everything together

**Files:**
- Create: `lua/codex/init.lua`
- Modify: `plugin/codex.lua`

**Step 1: Create init module with setup and commands**

```lua
-- lua/codex/init.lua
local M = {}

local config_mod = require("codex.config")
local terminal = require("codex.terminal")
local context = require("codex.context")

function M.setup(opts)
  local config = config_mod.setup(opts)

  terminal.setup(config)
  context.setup(terminal)

  vim.api.nvim_create_user_command("Codex", function()
    terminal.toggle()
  end, { desc = "Toggle Codex terminal" })

  vim.api.nvim_create_user_command("CodexOpen", function()
    terminal.open()
  end, { desc = "Open Codex terminal" })

  vim.api.nvim_create_user_command("CodexClose", function()
    terminal.close()
  end, { desc = "Close Codex terminal" })

  vim.api.nvim_create_user_command("CodexFocus", function()
    terminal.focus()
  end, { desc = "Focus Codex terminal" })

  vim.api.nvim_create_user_command("CodexSend", function()
    context.send_visual_selection()
  end, { range = true, desc = "Send visual selection to Codex" })

  vim.api.nvim_create_user_command("CodexSendFile", function()
    context.send_file_path()
  end, { desc = "Send current file path to Codex" })
end

return M
```

**Step 2: Update plugin entry point to support lazy loading**

```lua
-- plugin/codex.lua (updated)
if vim.g.loaded_codex then
  return
end
vim.g.loaded_codex = true
```

Note: The plugin entry point stays minimal. Users call `require("codex").setup({})` from their plugin manager config (e.g., lazy.nvim `config` function). This is the standard lazy.nvim pattern.

**Step 3: Smoke test full plugin loads**

Run: `nvim --headless -c "set rtp+=." -c "lua require('codex').setup({}); print('codex loaded'); vim.cmd('command Codex')" -c "qa" 2>&1`
Expected: Output includes `codex loaded` and shows the `Codex` command definition.

**Step 4: Commit**

```bash
git add lua/codex/init.lua plugin/codex.lua
git commit -m "feat: add init module wiring config, terminal, and context with user commands"
```

---

### Task 5: Manual integration test

**Step 1: Open Neovim with the plugin and test all commands**

Run Neovim interactively with the plugin on the runtimepath:

```bash
nvim -c "set rtp+=." -c "lua require('codex').setup({})"
```

Test checklist (manual):
- [ ] `:Codex` opens a terminal split on the right with `codex` CLI
- [ ] `:Codex` again closes the split (toggle)
- [ ] `:CodexOpen` re-opens the same terminal session
- [ ] `:CodexClose` hides the split without killing the process
- [ ] `:CodexFocus` moves cursor to the terminal
- [ ] Open a file, visually select text, run `:'<,'>CodexSend` — selected text appears in terminal
- [ ] `:CodexSendFile` sends the file path to terminal

**Step 2: Fix any issues found during testing**

**Step 3: Final commit if any fixes were made**

```bash
git add -A
git commit -m "fix: address issues found during integration testing"
```

---

### Task 6: Add README

**Files:**
- Create: `README.md`

**Step 1: Write README**

```markdown
# codex.nvim

A lightweight Neovim plugin that opens [OpenAI Codex CLI](https://github.com/openai/codex) in a side terminal split with context sending.

## Requirements

- Neovim >= 0.8.0
- [Codex CLI](https://github.com/openai/codex) installed and on your PATH

## Installation

### lazy.nvim

```lua
{
  "juanhinojo/codex.nvim",
  config = function()
    require("codex").setup()
  end,
  keys = {
    { "<leader>cx", "<cmd>Codex<cr>", desc = "Toggle Codex" },
    { "<leader>cs", ":<C-u>CodexSend<cr>", mode = "v", desc = "Send selection to Codex" },
    { "<leader>cf", "<cmd>CodexSendFile<cr>", desc = "Send file path to Codex" },
  },
}
```

## Configuration

```lua
require("codex").setup({
  terminal_cmd = "codex",           -- Codex CLI binary path
  split_side = "right",             -- "right", "left", "bottom", "top"
  split_width_percentage = 40,      -- % of screen width/height
  auto_close = true,                -- Close terminal buffer on process exit
})
```

## Commands

| Command        | Description                        |
|----------------|------------------------------------|
| `:Codex`       | Toggle terminal                    |
| `:CodexOpen`   | Open terminal                      |
| `:CodexClose`  | Close terminal (keep process)      |
| `:CodexFocus`  | Focus terminal window              |
| `:CodexSend`   | Send visual selection to terminal  |
| `:CodexSendFile` | Send current file path to terminal |
```

**Step 2: Commit**

```bash
git add README.md
git commit -m "docs: add README with installation and usage instructions"
```
