local api = vim.api
local sm = require('hyblm.pi_client')
local inbox = require('hyblm.pi_inbox')
local active, prompt_win, response_win, preview
local sessions = {}
local profiles = { personal = 'agent', thermo = 'work' }

local function valid(win)
  return win and api.nvim_win_is_valid(win)
end

local function scratch(ft)
  local buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'hide'
  vim.bo[buf].filetype = ft
  return buf
end

local function show_response()
  local gui = _G.nvright_preview
  if gui and gui.toggle then
    -- Nvright tracks the current Markdown buffer, even after it becomes hidden.
    api.nvim_buf_call(preview, function() gui.toggle(true) end)
  elseif not valid(response_win) or api.nvim_win_get_buf(response_win) ~= preview then
    response_win = api.nvim_open_win(preview, false, { split = 'right', win = -1 })
    vim.wo[response_win].wrap = true
  end
end

local function render(text)
  if not preview or not api.nvim_buf_is_valid(preview) then return end
  vim.bo[preview].modifiable = true
  api.nvim_buf_set_lines(preview, 0, -1, false, vim.split(text, '\n', { plain = true }))
  vim.bo[preview].modifiable = false
end

local function bar(s, status)
  if not valid(prompt_win) or api.nvim_win_get_buf(prompt_win) ~= s.buf then return end
  local badge = s.profile == 'thermo' and '%#DiagnosticError#■ THERMO' or '%#DiagnosticOk#● PERSONAL'
  local title = vim.fs.basename(s.cwd) .. ' · ' .. (s.model or '')
  vim.wo[prompt_win].winbar = badge .. '%*  ' .. title:gsub('%%', '%%%%') .. '%=' .. status:gsub('%%', '%%%%') .. '  '
end

local function transcript(s)
  s.client.request({ type = 'transcript', session = s.id, max = 120 }, function(data)
    if active ~= s then return end
    local answer = {}
    for _, item in ipairs(data.items) do
      if item.kind == 'user' then answer = {}
      elseif item.kind == 'assistant' then table.insert(answer, item.text) end
    end
    render(#answer > 0 and table.concat(answer, '\n\n') or '*No assistant response yet.*')
    if valid(prompt_win) and api.nvim_win_get_buf(prompt_win) == s.buf then inbox.read(s.profile, s.id) end
  end)
end

local function update(s, row)
  if active ~= s or row.id ~= s.id then return end
  local previous = s.state
  s.state, s.pid, s.model = row.state, row.pid, row.modelLabel
  if s.model and not s.model:find(' · ', 1, true) then s.model = s.model .. ' · off' end
  local status = row.tool and row.tool.name or row.state
  if row.state == 'waiting' then
    status = 'Needs input · :PiAttach'
  elseif row.state == 'failed' or (row.state == 'idle' and row.lastOutcome == 'error') then
    status = 'Failed'
    render('**Pi error**\n\n' .. (row.error or 'See :PiAttach for details'))
  elseif row.state == 'idle' or row.state == 'saved' then
    if previous ~= row.state then transcript(s) end
    status = 'Ctrl-S send · Esc <leader>i help'
  end
  bar(s, status)
end

local function send(s)
  if active ~= s or not s.client or not s.state then return vim.notify('Pi is not connected yet') end
  if s.sending then return end
  if s.state == 'waiting' then return vim.notify('Use :PiAttach to answer the dialog') end
  local text = vim.trim(table.concat(api.nvim_buf_get_lines(s.buf, 0, -1, false), '\n'))
  if text == '' then return end
  local tick = api.nvim_buf_get_changedtick(s.buf)
  s.sending = true
  bar(s, 'Sending…')
  s.client.request({ type = 'send', session = s.id, text = text }, function()
    s.sending = false
    if api.nvim_buf_is_valid(s.buf) and api.nvim_buf_get_changedtick(s.buf) == tick then
      api.nvim_buf_set_lines(s.buf, 0, -1, false, { '' })
    end
  end)
end

local function open(profile, dir, id, cwd)
  if active and active.sending then return vim.notify('Wait for Pi to accept the prompt') end
  if active and active.client then active.client.close() end
  local key = dir .. '/' .. id
  local s = sessions[key] or { profile = profile, dir = dir, id = id, cwd = cwd }
  sessions[key], active = s, s
  if not s.buf or not api.nvim_buf_is_valid(s.buf) then
    s.buf = scratch('pi_prompt')
    for _, lhs in ipairs({ '<C-s>', '<C-CR>' }) do
      vim.keymap.set({ 'n', 'i' }, lhs, function() send(s) end, { buffer = s.buf, desc = 'Send to Pi' })
    end
  end
  if not valid(prompt_win) or vim.bo[api.nvim_win_get_buf(prompt_win)].filetype ~= 'pi_prompt' then
    prompt_win = api.nvim_open_win(s.buf, true, { split = 'below', height = 6 })
  else
    api.nvim_win_set_buf(prompt_win, s.buf)
    api.nvim_set_current_win(prompt_win)
  end
  -- mini.clue skips unlisted scratch buffers by default.
  if _G.MiniClue then MiniClue.enable_buf_triggers(s.buf) end
  vim.wo[prompt_win].wrap = true
  vim.wo[prompt_win].number = false
  vim.wo[prompt_win].relativenumber = false
  bar(s, 'Connecting…')
  if not preview or not api.nvim_buf_is_valid(preview) then preview = scratch('markdown') end
  render('*' .. profile:upper() .. ' · ' .. id .. '*')
  show_response()
  s.state = nil
  s.client = sm.connect(dir, function(row) update(s, row) end, function(err)
    s.client, s.sending = nil, false
    bar(s, 'Disconnected · :Pi')
    vim.notify('Pi: ' .. err, vim.log.levels.ERROR)
  end)
  if not s.client then return end
  s.client.request({ type = 'subscribe' }, function(data)
    for _, row in ipairs(data.sessions) do
      if row.id == id then return update(s, row) end
    end
    vim.notify('Pi session no longer exists. Use :PiSessions')
  end)
  vim.cmd.startinsert()
end

local function configure(kind)
  local s = active
  if not s or not s.client or not s.pid then return vim.notify('Open a live Pi session first') end
  sm.configure(s, kind, nil, function(data)
    if active ~= s then return end
    vim.ui.select(data.options, {
      prompt = ('Pi %s · %s'):format(kind, s.profile),
      format_item = function(item) return (item == data.current and '● ' or '  ') .. item end,
    }, function(item)
      if not item or item == data.current or active ~= s then return end
      sm.configure(s, kind, item, function(result)
        vim.notify(('Pi %s · %s'):format(kind, result.current))
      end)
    end)
  end)
end

api.nvim_create_user_command('PiModel', function() configure('model') end, {})
api.nvim_create_user_command('PiThinking', function() configure('thinking') end, {})
vim.keymap.set('n', '<leader>im', '<cmd>PiModel<CR>', { desc = 'Select Pi model' })
vim.keymap.set('n', '<leader>it', '<cmd>PiThinking<CR>', { desc = 'Select Pi thinking level' })

local function choose(profile, new)
  if profile == '' then
    return vim.ui.select({ 'personal', 'thermo' }, { prompt = 'Pi profile' }, function(p)
      if p then choose(p, new) end
    end)
  end
  if not profiles[profile] then return vim.notify('Use personal or thermo') end
  if vim.fn.executable(sm.executable) ~= 1 then return vim.notify('Pi launcher not found: check ~/.local/bin/pi-sm') end
  local dir = vim.fs.joinpath(vim.env.HOME, '.pi', profiles[profile])
  local cwd = vim.fn.getcwd()
  if new then
    sm.run(dir, { 'new', '--bg', '--cwd', cwd }, function(res)
      local id = res.stderr:match('started ([%w_.-]+)')
      if not id then return vim.notify('Missing session ID. Check :PiSessions') end
      open(profile, dir, id, cwd)
    end)
  else
    sm.run(dir, { 'list', '--json' }, function(res)
      local rows = vim.json.decode(res.stdout)
      local function pick(all)
        local items = vim.tbl_filter(function(r) return all or r.cwd == cwd end, rows)
        table.insert(items, { action = all and 'Current directory' or 'All directories' })
        table.insert(items, { action = 'New session' })
        vim.ui.select(items, { prompt = 'Pi · ' .. profile, format_item = function(r)
          if r.action then return r.action end
          local title = r.name or r.lastPrompt or r.id
          return ('%s%s  %s  %s'):format(r.unread and '● ' or '', r.state, vim.fs.basename(r.cwd), title:gsub('%s+', ' '):sub(1, 80))
        end }, function(r)
          if not r then return end
          if r.id then open(profile, dir, r.id, r.cwd)
          elseif r.action == 'New session' then choose(profile, true)
          else pick(not all) end
        end)
      end
      pick(false)
    end)
  end
end

for name, new in pairs({ PiNew = true, PiSessions = false }) do
  api.nvim_create_user_command(name, function(opts) choose(opts.args, new) end,
    { nargs = '?', complete = function() return { 'personal', 'thermo' } end })
end
api.nvim_create_user_command('Pi', function()
  if not active then return choose('', false) end
  if valid(prompt_win) and api.nvim_win_get_buf(prompt_win) == active.buf and active.client then
    api.nvim_win_hide(prompt_win)
    prompt_win = nil
    return
  end
  open(active.profile, active.dir, active.id, active.cwd)
end, {})
api.nvim_create_user_command('PiResponse', function()
  if not active then return end
  if not api.nvim_buf_is_valid(preview) then
    preview = scratch('markdown')
    if active.client then transcript(active) end
  end
  show_response()
end, {})
api.nvim_create_user_command('PiInterrupt', function()
  if active and active.client then active.client.request({ type = 'interrupt', session = active.id }) end
end, {})
api.nvim_create_user_command('PiAttach', function()
  if not active then return end
  vim.cmd('botright new')
  vim.fn.jobstart({ sm.executable, 'attach', active.id }, { term = true, env = { PI_CODING_AGENT_DIR = active.dir } })
  vim.cmd.startinsert()
end, {})
vim.keymap.set('n', '<leader>ii', '<cmd>Pi<CR>', { desc = 'Toggle Pi prompt' })
vim.keymap.set('n', '<leader>in', '<cmd>PiNew<CR>', { desc = 'New Pi session' })
inbox.setup({ open = open, new = function() choose('', true) end })
api.nvim_create_user_command('PiInbox', inbox.open, {})
api.nvim_create_user_command('PiNext', inbox.next, {})
vim.keymap.set('n', '<leader>ia', '<cmd>PiInbox<CR>', { desc = 'Pi inbox' })
vim.keymap.set('n', '<leader>ij', '<cmd>PiNext<CR>', { desc = 'Next Pi needing attention' })
