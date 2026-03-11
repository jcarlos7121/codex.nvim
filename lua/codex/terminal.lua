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
  if not config then
    vim.notify("[codex.nvim] terminal.setup() must be called first.", vim.log.levels.ERROR)
    return
  end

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
  vim.cmd("enew")
  local terminal_cmd = config.terminal_cmd
  state.jobid = vim.fn.termopen(terminal_cmd, {
    on_exit = function(_, exit_code, _)
      if exit_code ~= 0 then
        vim.schedule(function()
          vim.notify("[codex.nvim] Codex exited with code " .. exit_code, vim.log.levels.WARN)
        end)
      end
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
