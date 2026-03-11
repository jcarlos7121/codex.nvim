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

  local start_pos, end_pos, sel_mode
  local mode = vim.fn.mode()
  if mode == "v" or mode == "V" or mode == "\22" then
    start_pos = vim.fn.getpos("v")
    end_pos = vim.fn.getpos(".")
    sel_mode = mode
  else
    -- Called from command-line after visual selection (e.g. :'<,'>CodexSend)
    sel_mode = vim.fn.visualmode()
    if sel_mode == "" then
      vim.notify("[codex.nvim] No visual selection.", vim.log.levels.WARN)
      return
    end
    start_pos = vim.fn.getpos("'<")
    end_pos = vim.fn.getpos("'>")
  end

  local lines = vim.fn.getregion(start_pos, end_pos, { type = sel_mode })

  if #lines == 0 then
    vim.notify("[codex.nvim] Empty selection.", vim.log.levels.WARN)
    return
  end

  local text = table.concat(lines, "\n")
  vim.api.nvim_chan_send(jobid, text)

  if mode == "v" or mode == "V" or mode == "\22" then
    vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "n", false)
  end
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
