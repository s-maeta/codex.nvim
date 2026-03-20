local config = require("codex.config")
local external_context = require("codex.external_context")
local state = require("codex.state")
local ui = require("codex.ui")

local M = {}

local tracking_initialized = false

local function notify(msg, level)
  vim.notify(msg, level or vim.log.levels.INFO, { title = "codex.nvim" })
end

local function current_cwd()
  return vim.uv.cwd() or vim.fn.getcwd()
end

local function compute_selection_from_positions(bufnr, start_row, start_col, end_row, end_col)
  if not start_row or not end_row or start_row == 0 or end_row == 0 then
    return nil
  end

  if start_row > end_row or (start_row == end_row and start_col > end_col) then
    start_row, end_row = end_row, start_row
    start_col, end_col = end_col, start_col
  end

  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row - 1, end_row, false)
  if #lines == 0 then
    return nil
  end

  lines[1] = string.sub(lines[1], start_col + 1)
  lines[#lines] = string.sub(lines[#lines], 1, end_col + 1)

  return {
    start_row = start_row,
    end_row = end_row,
    text = table.concat(lines, "\n"),
  }
end

local function get_visual_selection(bufnr)
  local snapshot = ui.get_context_selection()
  if snapshot then
    return compute_selection_from_positions(
      bufnr,
      snapshot.start_row,
      snapshot.start_col,
      snapshot.end_row,
      snapshot.end_col
    )
  end

  local start_pos = vim.api.nvim_buf_get_mark(bufnr, "<")
  local end_pos = vim.api.nvim_buf_get_mark(bufnr, ">")
  return compute_selection_from_positions(bufnr, start_pos[1], start_pos[2], end_pos[1], end_pos[2])
end

local function get_cursor_context(bufnr, line_count)
  local cursor = ui.get_context_cursor()
  local row = cursor[1]
  local start_row = math.max(1, row - line_count)
  local end_row = math.min(vim.api.nvim_buf_line_count(bufnr), row + line_count)
  local lines = vim.api.nvim_buf_get_lines(bufnr, start_row - 1, end_row, false)

  return {
    row = row,
    start_row = start_row,
    end_row = end_row,
    text = table.concat(lines, "\n"),
  }
end

local function is_codex_buffer(bufnr)
  local name = vim.api.nvim_buf_get_name(bufnr)
  return name ~= "" and vim.startswith(name, "codex://")
end

local function update_editor_context()
  local cfg = config.get().auto_context or {}
  if not cfg.enabled then
    state.set_editor_context(nil)
    state.set_context_summary(nil)
    return
  end

  local winid = vim.api.nvim_get_current_win()
  local bufnr = vim.api.nvim_get_current_buf()
  if is_codex_buffer(bufnr) then
    return
  end

  local mode = vim.fn.mode()
  local selection_snapshot = nil
  if cfg.include_selection and (mode == "v" or mode == "V" or mode == "\22") then
    local anchor = vim.fn.getpos("v")
    local cursor = vim.fn.getcurpos()
    selection_snapshot = {
      start_row = anchor[2],
      start_col = anchor[3] - 1,
      end_row = cursor[2],
      end_col = cursor[3] - 1,
    }
  end

  ui.set_source(winid, bufnr, selection_snapshot)

  local context = {
    bufnr = bufnr,
    winid = winid,
    path = vim.api.nvim_buf_get_name(bufnr),
    filetype = vim.bo[bufnr].filetype,
    summary = {},
  }

  if cfg.include_current_file and context.path ~= "" then
    context.summary[#context.summary + 1] = "file: " .. context.path
  end

  if context.filetype and context.filetype ~= "" then
    context.summary[#context.summary + 1] = "filetype: " .. context.filetype
  end

  local selection = selection_snapshot and get_visual_selection(bufnr) or nil
  if selection and selection.text ~= "" then
    context.kind = "selection"
    context.start_row = selection.start_row
    context.end_row = selection.end_row
    context.text = selection.text
    context.summary[#context.summary + 1] = string.format("selection: lines %d-%d", selection.start_row, selection.end_row)
  else
    local cursor_context = get_cursor_context(bufnr, cfg.cursor_context_lines or 12)
    context.kind = "cursor"
    context.row = cursor_context.row
    context.start_row = cursor_context.start_row
    context.end_row = cursor_context.end_row
    context.text = cursor_context.text
    context.summary[#context.summary + 1] = string.format(
      "cursor context: lines %d-%d around %d",
      cursor_context.start_row,
      cursor_context.end_row,
      cursor_context.row
    )
  end

  state.set_editor_context(context)
  state.set_context_summary(context.summary)

  local external_cfg = config.get().external_context or {}
  if external_cfg.enabled then
    external_context.schedule_publish(external_cfg, {
      session_name = external_cfg.session_name,
      cwd = current_cwd(),
      updated_at = os.time(),
      file_path = context.path,
      filetype = context.filetype,
      selection = context.kind == "selection" and {
        start_line = context.start_row,
        end_line = context.end_row,
        text = context.text,
      } or nil,
      cursor = context.kind == "cursor" and {
        line = context.row,
        context_start_line = context.start_row,
        context_end_line = context.end_row,
        text = context.text,
      } or nil,
    })
    state.set_external_context_status("publishing to " .. external_cfg.session_name)
  else
    state.set_external_context_status(nil)
  end
end

local function setup_tracking()
  if tracking_initialized then
    return
  end

  tracking_initialized = true
  local group = vim.api.nvim_create_augroup("CodexNvimContextTracking", { clear = true })
  vim.api.nvim_create_autocmd({ "BufEnter", "CursorMoved", "CursorMovedI", "ModeChanged", "WinEnter" }, {
    group = group,
    callback = function()
      pcall(update_editor_context)
    end,
  })
end

function M.setup(opts)
  config.setup(opts)
  setup_tracking()
end

function M.open()
  ui.open()
end

function M.close()
  ui.close()
end

function M.toggle()
  ui.toggle()
end

function M.register_commands()
  vim.api.nvim_create_user_command("CodexContextOpen", function()
    M.open()
  end, {})

  vim.api.nvim_create_user_command("CodexContextClose", function()
    M.close()
  end, {})

  vim.api.nvim_create_user_command("CodexContextToggle", function()
    M.toggle()
  end, {})

  vim.api.nvim_create_user_command("CodexOpen", function()
    M.open()
  end, {})

  vim.api.nvim_create_user_command("CodexClose", function()
    M.close()
  end, {})

  vim.api.nvim_create_user_command("CodexToggle", function()
    M.toggle()
  end, {})

  vim.api.nvim_create_user_command("CodexContextEnable", function()
    local cfg = config.get()
    cfg.external_context.enabled = true
    update_editor_context()
    notify("Enabled external Codex editor context publishing")
  end, {})

  vim.api.nvim_create_user_command("CodexContextDisable", function()
    local cfg = config.get()
    cfg.external_context.enabled = false
    state.set_external_context_status("disabled")
    notify("Disabled external Codex editor context publishing")
  end, {})
end

return M
