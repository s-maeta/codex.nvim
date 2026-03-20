local config = require("codex.config")
local state = require("codex.state")

local M = {}

local ui_state = {
  context_buf = nil,
  context_win = nil,
  source_buf = nil,
  source_win = nil,
  source_selection = nil,
}

local function ensure_buf(buf, name, filetype)
  if buf and vim.api.nvim_buf_is_valid(buf) then
    return buf
  end
  buf = vim.api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = "hide"
  vim.bo[buf].swapfile = false
  vim.bo[buf].modifiable = false
  vim.bo[buf].filetype = filetype
  vim.api.nvim_buf_set_name(buf, name)
  return buf
end

local function set_lines(buf, lines)
  vim.bo[buf].modifiable = true
  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
end

local function ensure_windows()
  local win_cfg = config.get().window
  ui_state.context_buf = ensure_buf(ui_state.context_buf, "codex://context", "markdown")

  if not (ui_state.context_win and vim.api.nvim_win_is_valid(ui_state.context_win)) then
    vim.cmd(win_cfg.position == "left" and "topleft vnew" or "botright vnew")
    ui_state.context_win = vim.api.nvim_get_current_win()
    vim.api.nvim_win_set_width(ui_state.context_win, win_cfg.width)
    vim.api.nvim_win_set_buf(ui_state.context_win, ui_state.context_buf)
    vim.wo[ui_state.context_win].number = false
    vim.wo[ui_state.context_win].relativenumber = false
    vim.wo[ui_state.context_win].wrap = true
    vim.wo[ui_state.context_win].signcolumn = "no"
  end
end

local function render_context(snapshot)
  if not (ui_state.context_buf and vim.api.nvim_buf_is_valid(ui_state.context_buf)) then
    return
  end

  local lines = {
    "# Context",
    "",
  }

  if snapshot.external_context_status then
    lines[#lines + 1] = "publish: " .. snapshot.external_context_status
    lines[#lines + 1] = ""
  end

  if not snapshot.context_summary then
    lines[#lines + 1] = "No tracked context yet"
  else
    for _, line in ipairs(snapshot.context_summary) do
      lines[#lines + 1] = line
    end
  end

  set_lines(ui_state.context_buf, lines)
end

function M.render(snapshot)
  render_context(snapshot)
end

function M.open()
  ensure_windows()
  M.render(state.get())
end

function M.close()
  for _, win in ipairs({ ui_state.context_win }) do
    if win and vim.api.nvim_win_is_valid(win) then
      vim.api.nvim_win_close(win, true)
    end
  end
  ui_state.context_win = nil
end

function M.toggle()
  if ui_state.context_win and vim.api.nvim_win_is_valid(ui_state.context_win) then
    M.close()
    return
  end
  M.open()
end

function M.get_context_cursor()
  if ui_state.source_win and vim.api.nvim_win_is_valid(ui_state.source_win) then
    return vim.api.nvim_win_get_cursor(ui_state.source_win)
  end

  return vim.api.nvim_win_get_cursor(0)
end

function M.get_context_selection()
  return ui_state.source_selection
end

function M.set_source(winid, bufnr, selection)
  ui_state.source_win = winid
  ui_state.source_buf = bufnr
  ui_state.source_selection = selection
end

state.subscribe(function(snapshot)
  vim.schedule(function()
    if ui_state.context_win and vim.api.nvim_win_is_valid(ui_state.context_win) then
      M.render(snapshot)
    end
  end)
end)

return M
