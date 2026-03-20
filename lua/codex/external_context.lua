local M = {}

local timer

local function parse_endpoint(endpoint)
  local host, port, path = endpoint:match("^http://([^:/]+):?(%d*)(/.*)$")
  if not host then
    return nil, "invalid external_context.endpoint: " .. tostring(endpoint)
  end

  return {
    host = host,
    port = tonumber(port) or 80,
    path = path,
  }
end

local function build_request(parsed, payload, token)
  local body = vim.json.encode(payload)
  local headers = {
    string.format("POST %s HTTP/1.1", parsed.path),
    string.format("Host: %s:%d", parsed.host, parsed.port),
    "Content-Type: application/json",
    string.format("Content-Length: %d", #body),
    "Connection: close",
  }

  if token and token ~= "" then
    headers[#headers + 1] = "X-Codex-Nvim-Token: " .. token
  end

  return table.concat(headers, "\r\n") .. "\r\n\r\n" .. body
end

local function publish_now(cfg, payload)
  local parsed, err = parse_endpoint(cfg.endpoint)
  if not parsed then
    return false, err
  end

  local client = vim.uv.new_tcp()
  if not client then
    return false, "failed to create tcp client"
  end

  client:connect(parsed.host, parsed.port, function(connect_err)
    if connect_err then
      client:close()
      return
    end

    local request = build_request(parsed, payload, cfg.token)
    client:write(request, function(write_err)
      if write_err then
        client:close()
        return
      end

      client:read_start(function(_, chunk)
        if not chunk then
          client:read_stop()
          client:close()
        end
      end)
    end)
  end)

  return true
end

function M.schedule_publish(cfg, payload)
  if timer then
    timer:stop()
    timer:close()
    timer = nil
  end

  timer = vim.uv.new_timer()
  timer:start(cfg.publish_debounce_ms or 120, 0, function()
    timer:stop()
    timer:close()
    timer = nil
    vim.schedule(function()
      publish_now(cfg, payload)
    end)
  end)
end

return M
