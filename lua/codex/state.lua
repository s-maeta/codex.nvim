local M = {}

local listeners = {}

local state = {
  context_summary = nil,
  editor_context = nil,
  external_context_status = nil,
}

local function emit()
  local snapshot = vim.deepcopy(state)
  for _, listener in ipairs(listeners) do
    pcall(listener, snapshot)
  end
end

function M.subscribe(listener)
  listeners[#listeners + 1] = listener
  listener(vim.deepcopy(state))
end

function M.get()
  return state
end

function M.patch(patch)
  for key, value in pairs(patch) do
    state[key] = value
  end
  emit()
end

function M.set_context_summary(summary)
  state.context_summary = summary
  emit()
end

function M.set_editor_context(editor_context)
  state.editor_context = editor_context
  emit()
end

function M.set_external_context_status(status)
  state.external_context_status = status
  emit()
end

return M
