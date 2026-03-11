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
