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
