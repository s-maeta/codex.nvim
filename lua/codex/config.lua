local M = {}

local defaults = {
  window = {
    position = "right",
    width = 50,
  },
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
    token = nil,
  },
}

M.values = vim.deepcopy(defaults)

function M.setup(opts)
  M.values = vim.tbl_deep_extend("force", vim.deepcopy(defaults), opts or {})
  return M.values
end

function M.get()
  return M.values
end

return M
