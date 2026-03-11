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
