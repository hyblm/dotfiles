local api = vim.api
local sm = require('hyblm.pi_client')
local M = {}
local ns = api.nvim_create_namespace('pi_inbox')
local file = vim.fn.stdpath('state') .. '/pi-inbox.json'
local ok, saved = pcall(function() return vim.json.decode(table.concat(vim.fn.readfile(file), '\n')) end)
local meta = ok and type(saved) == 'table' and saved or {}
local rows, targets, buf, win, timer = {}, {}, nil, nil, nil
local all, profile, cwd, hooks = false, 'all', nil, nil
local icons = { attention = '󰂞', working = '󰔟', idle = '󰋚', settled = '󰄬', snoozed = '󰒲', pinned = '󰐃' }
local order = { 'pinned', 'attention', 'working', 'idle', 'snoozed', 'settled' }
local names = { pinned = 'PINNED', attention = 'NEEDS ATTENTION', working = 'WORKING', idle = 'IDLE', snoozed = 'SNOOZED', settled = 'SETTLED' }
local fetching = false

local function key(r) return r.profile .. '/' .. r.id end
local function info(r)
  local k = key(r)
  meta[k] = meta[k] or {}
  return meta[k]
end
local function stamp(r) return r.lastActivityAt or r.createdAt or 0 end
local function unread(r) return r.unread and stamp(r) > (info(r).readAt or 0) end
local function attention(r)
  return r.state == 'waiting' or r.state == 'failed' or r.lastOutcome == 'error' or unread(r)
end
local function working(r) return r.state == 'working' or r.state == 'starting' end
local function group(r)
  local m = info(r)
  -- New activity wakes deferred tasks, but opening a response doesn't settle it.
  if m.settledAt and stamp(r) <= m.settledAt and not working(r) and r.state ~= 'waiting' then return 'settled' end
  if m.snoozedUntil and m.snoozedUntil > os.time() and stamp(r) <= (m.snoozedAt or 0) and r.state ~= 'waiting' then return 'snoozed' end
  if m.pinned then return 'pinned' end
  if attention(r) then return 'attention' end
  return working(r) and 'working' or 'idle'
end
local function persist()
  vim.fn.mkdir(vim.fs.dirname(file), 'p')
  local tmp = file .. '.' .. vim.fn.getpid()
  vim.fn.writefile({ vim.json.encode(meta) }, tmp)
  vim.uv.fs_rename(tmp, file)
end
local function visible(r) return (all or r.cwd == cwd) and (profile == 'all' or profile == r.profile) end
local function title(r) return (r.name or r.lastPrompt or r.id):gsub('%s+', ' ') end
local function sorted()
  local result = vim.tbl_filter(visible, rows)
  table.sort(result, function(a, b)
    local ga, gb = vim.fn.index(order, group(a)), vim.fn.index(order, group(b))
    if ga ~= gb then return ga < gb end
    if stamp(a) ~= stamp(b) then return stamp(a) > stamp(b) end
    return key(a) < key(b)
  end)
  return result
end
local function render()
  if not win or not api.nvim_win_is_valid(win) then return end
  local previous = targets[api.nvim_win_get_cursor(win)[1]]
  local lines = { ('  󰇮 Pi Inbox   %s · %s'):format(all and 'all directories' or vim.fs.basename(cwd), profile), '' }
  targets = {}
  local last
  for _, r in ipairs(sorted()) do
    local section = group(r)
    if section ~= last then
      lines[#lines + 1] = '  ' .. icons[section] .. ' ' .. names[section]
      last = section
    end
    local state = r.state == 'waiting' and '󰋗' or (r.state == 'failed' or r.lastOutcome == 'error') and '󰅚'
      or unread(r) and '󰇮' or working(r) and icons.working or icons.idle
    local text = ('  %s %-8s  %s  /  %s'):format(state, r.profile == 'thermo' and 'THERMO' or 'PERSONAL', title(r), vim.fs.basename(r.cwd))
    lines[#lines + 1] = vim.fn.strcharpart(text, 0, api.nvim_win_get_width(win) - 2)
    targets[#lines] = r
  end
  if #lines == 2 then lines[#lines + 1] = '  No sessions here. Press n to start one.' end
  lines[#lines + 1] = ''
  lines[#lines + 1] = '  Enter open · n new · s settle/reopen · p pin · z snooze'
  lines[#lines + 1] = '  Tab directories · P profile · r refresh · q close'
  vim.bo[buf].modifiable = true
  api.nvim_buf_set_lines(buf, 0, -1, false, lines)
  vim.bo[buf].modifiable = false
  api.nvim_buf_clear_namespace(buf, ns, 0, -1)
  local cursor
  for line, r in pairs(targets) do
    api.nvim_buf_add_highlight(buf, ns, r.profile == 'thermo' and 'DiagnosticError' or 'DiagnosticOk', line - 1, 0, -1)
    if previous and key(previous) == key(r) then cursor = line end
  end
  if cursor then api.nvim_win_set_cursor(win, { cursor, 0 }) end
end
local function refresh()
  if fetching then return end
  fetching = true
  local pending, result = 0, {}
  for _, p in ipairs({ 'personal', 'thermo' }) do
    local dir = vim.fs.joinpath(vim.env.HOME, '.pi', p == 'thermo' and 'work' or 'agent')
    -- Don't start a second supervisor just to open the inbox.
    if vim.uv.fs_stat(dir .. '/pi-session-manager/sessions') then
      pending = pending + 1
      vim.system({ sm.executable, 'list', '--json' }, { env = { PI_CODING_AGENT_DIR = dir }, text = true, timeout = 10000 }, vim.schedule_wrap(function(res)
        local success, records = pcall(vim.json.decode, res.stdout or '')
        if res.code == 0 and success and type(records) == 'table' then
          for _, r in ipairs(records) do r.profile, r.dir = p, dir; result[#result + 1] = r end
        else
          for _, r in ipairs(rows) do if r.profile == p then result[#result + 1] = r end end
        end
        pending = pending - 1
        if pending == 0 then rows, fetching = result, false; render() end
      end))
    end
  end
  if pending == 0 then rows, fetching = {}, false; render() end
end
local function close()
  if timer then timer:stop(); timer:close(); timer = nil end
  if win and api.nvim_win_is_valid(win) then api.nvim_win_close(win, true) end
  win = nil
end
local function selected() return win and targets[api.nvim_win_get_cursor(win)[1]] end
local function action(kind)
  local r = selected()
  if not r then return end
  local m = info(r)
  if kind == 'pin' then m.pinned = not m.pinned
  elseif kind == 'settle' then
    if working(r) or r.state == 'waiting' then return vim.notify('Wait for the agent to finish before settling') end
    m.settledAt = group(r) ~= 'settled' and math.max(stamp(r), os.time() * 1000) or nil
    m.readAt = stamp(r)
  elseif kind == 'snooze' then
    return vim.ui.select({ '30 minutes', '2 hours', 'Tomorrow', 'Wake now' }, { prompt = 'Snooze session' }, function(choice, index)
      if not choice then return end
      m.snoozedAt = stamp(r)
      m.snoozedUntil = nil
      if index ~= 4 then m.snoozedUntil = os.time() + ({ 1800, 7200, 86400 })[index] end
      persist(); render()
    end)
  end
  persist(); render()
end
function M.read(profile_name, id, activity)
  local m = info({ profile = profile_name, id = id })
  m.readAt = activity or os.time() * 1000
  persist()
end
function M.open()
  if win and api.nvim_win_is_valid(win) then api.nvim_set_current_win(win); return end
  cwd = vim.fn.getcwd()
  buf = api.nvim_create_buf(false, true)
  vim.bo[buf].bufhidden = 'wipe'
  vim.bo[buf].filetype = 'pi_inbox'
  local width, height = math.min(100, vim.o.columns - 4), math.min(28, vim.o.lines - 4)
  win = api.nvim_open_win(buf, true, { relative = 'editor', width = width, height = height, row = math.floor((vim.o.lines - height) / 2) - 1, col = math.floor((vim.o.columns - width) / 2), border = 'rounded', style = 'minimal', title = ' 󰇮 Pi Inbox ', title_pos = 'center' })
  vim.wo[win].cursorline = true
  local function map(lhs, fn) vim.keymap.set('n', lhs, fn, { buffer = buf, silent = true }) end
  map('q', close); map('<Esc>', close)
  map('<CR>', function()
    local r = selected()
    if r then M.read(r.profile, r.id, stamp(r)); close(); hooks.open(r.profile, r.dir, r.id, r.cwd) end
  end)
  map('n', function() close(); hooks.new() end)
  map('s', function() action('settle') end)
  map('p', function() action('pin') end)
  map('z', function() action('snooze') end)
  map('<Tab>', function() all = not all; render() end)
  map('P', function() profile = ({ all = 'personal', personal = 'thermo', thermo = 'all' })[profile]; render() end)
  map('r', refresh)
  api.nvim_create_autocmd('WinClosed', { pattern = tostring(win), once = true, callback = function()
    if timer then timer:stop(); timer:close(); timer = nil end
  end })
  render(); refresh()
  timer = vim.uv.new_timer()
  timer:start(2000, 2000, vim.schedule_wrap(refresh))
end
function M.next()
  cwd = vim.fn.getcwd()
  refresh()
  local function jump()
  if fetching then return vim.defer_fn(jump, 100) end
  for _, r in ipairs(sorted()) do
    if attention(r) and group(r) ~= 'settled' and group(r) ~= 'snoozed' then
      M.read(r.profile, r.id, stamp(r))
      return hooks.open(r.profile, r.dir, r.id, r.cwd)
    end
  end
  vim.notify('No sessions need attention.')
  end
  jump()
end
function M.setup(callbacks) hooks = callbacks end
return M
