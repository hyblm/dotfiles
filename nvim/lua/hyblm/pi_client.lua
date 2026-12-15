-- Private JSONL protocol of @therealbrewerjack/pi-session-manager 0.4.3.
-- Let its CLI handle daemon startup, environment filtering and worker creation.
-- Nvright may start Neovim without the interactive shell's PATH.
local launcher = vim.fn.expand('~/.local/bin/pi-sm')
local M = { executable = vim.fn.executable(launcher) == 1 and launcher or 'pi-sm' }

function M.run(dir, args, done)
  local cmd = vim.list_extend({ M.executable }, args)
  vim.system(cmd, { env = { PI_CODING_AGENT_DIR = dir }, text = true, timeout = 120000 }, vim.schedule_wrap(function(res)
    if res.code ~= 0 then
      vim.notify('Pi: ' .. vim.trim(res.stderr or 'pi-sm failed'), vim.log.levels.ERROR)
      return
    end
    done(res)
  end))
end

local function socket(dir)
  local root = dir .. '/pi-session-manager'
  if #(root .. '/workers/') + 53 > 103 then
    local tmp = vim.env.XDG_RUNTIME_DIR or vim.uv.os_tmpdir()
    root = ('%s/pi-sm-%d-%s'):format(tmp, vim.uv.getuid(), vim.fn.sha256(dir):sub(1, 8))
  end
  return root .. '/supervisor.sock'
end

local function connect(path, changed, disconnected)
  local channel, partial, serial, pending = nil, '', 0, {}
  local client = {}

  function client.close()
    if channel then
      local id = channel
      channel = nil
      pcall(vim.fn.chanclose, id)
    end
  end

  local function fail(reason)
    client.close()
    disconnected(reason)
  end

  local function receive(_, lines)
    if not channel then return end
    if #lines == 1 and lines[1] == '' then return fail('Supervisor disconnected') end
    lines[1] = partial .. lines[1]
    partial = table.remove(lines)
    for _, line in ipairs(lines) do
      local ok, msg = pcall(vim.json.decode, line, { luanil = { object = true } })
      if not ok then return fail('Invalid supervisor response') end
      if msg.type == 'changed' then
        changed(msg.record)
      elseif msg.type == 'response' and pending[msg.id] then
        local callback = pending[msg.id]
        pending[msg.id] = nil
        if msg.ok then callback(msg.data) else fail(msg.error or 'Request failed'); return end
      end
    end
  end

  local ok, id = pcall(vim.fn.sockconnect, 'pipe', path, { on_data = vim.schedule_wrap(receive) })
  if not ok or id <= 0 then return fail('Cannot connect to pi-sm: ' .. tostring(id)) end
  channel = id
  function client.request(msg, done)
    serial = serial + 1
    msg.id = serial
    pending[serial] = done or function() end
    local sent, result = pcall(vim.fn.chansend, channel, vim.json.encode(msg) .. '\n')
    if not sent or result == 0 then return fail('Cannot send to supervisor') end
    local key = serial
    vim.defer_fn(function()
      if channel and pending[key] then fail('Supervisor request timed out') end
    end, 120000)
  end
  return client
end

function M.connect(dir, changed, disconnected)
  return connect(socket(dir), changed, disconnected)
end

function M.configure(s, kind, value, done)
  local path = ('%s/pi-session-manager/nvim/%s.sock'):format(s.dir, s.pid)
  if not vim.uv.fs_stat(path) then
    return vim.notify('Pi controls unavailable. Use :PiAttach and /reload, or start a new session.', vim.log.levels.WARN)
  end
  local client = connect(path, nil, function(err) vim.notify('Pi: ' .. err, vim.log.levels.ERROR) end)
  if client then
    client.request({ type = kind, session = s.id, value = value }, function(data)
      client.close()
      done(data)
    end)
  end
end

return M
