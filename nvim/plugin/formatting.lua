local group = vim.api.nvim_create_augroup("hyblm.format", { clear = true })
local web = {
  javascript = true,
  javascriptreact = true,
  typescript = true,
  typescriptreact = true,
  astro = true,
  vue = true,
  svelte = true,
  css = true,
  scss = true,
  html = true,
  json = true,
  jsonc = true,
}

local function package_manager(root)
  if vim.uv.fs_stat(root .. "/pnpm-lock.yaml") then
    return "pnpm"
  end
  if vim.uv.fs_stat(root .. "/yarn.lock") then
    return "yarn"
  end
  if vim.uv.fs_stat(root .. "/bun.lockb") or vim.uv.fs_stat(root .. "/bun.lock") then
    return "bun"
  end
  return "npm"
end

local function project_command(buf)
  if not web[vim.bo[buf].filetype] then
    return
  end
  local root = vim.fs.root(buf, "package.json")
  if not root then
    return
  end
  local manifest = root .. "/package.json"
  -- BufWritePre can only verify the old manifest, not the script about to be written.
  if vim.api.nvim_buf_get_name(buf) == manifest then
    return
  end
  local ok, package = pcall(function()
    return vim.json.decode(table.concat(vim.fn.readfile(manifest), "\n"))
  end)
  if
    not ok
    or type(package) ~= "table"
    or type(package.scripts) ~= "table"
    or type(package.scripts.format) ~= "string"
  then
    return
  end

  -- A format script can run arbitrary project code. Only run it in trusted projects.
  if not vim.secure.read(manifest) then
    return
  end
  local manager = package_manager(root)
  if vim.fn.executable(manager) == 0 then
    vim.notify(manager .. " not found; skipping project formatter", vim.log.levels.WARN)
    return
  end
  local cmd = { manager, "run", "format" }
  if manager == "npm" then
    table.insert(cmd, "--")
  end
  table.insert(cmd, "./" .. vim.fs.relpath(root, vim.api.nvim_buf_get_name(buf)))
  return { cmd = cmd, cwd = root }
end

local function format_json(buf)
  local input = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
  local result = vim.system({ "jq", "." }, { stdin = input, text = true }):wait()
  if result.code ~= 0 then
    vim.notify(result.stderr, vim.log.levels.WARN)
    return
  end
  local output = result.stdout:gsub("\n$", "")
  if input ~= output then
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, vim.split(output, "\n", { plain = true }))
  end
end

local priority = { stylua = 1, oxfmt = 2, astro = 3 }
local function format_lsp(buf)
  local clients = vim.lsp.get_clients({ bufnr = buf, method = "textDocument/formatting" })
  table.sort(clients, function(a, b)
    local x, y = priority[a.name] or 10, priority[b.name] or 10
    if x ~= y then
      return x < y
    end
    if a.name ~= b.name then
      return a.name < b.name
    end
    return a.id < b.id
  end)
  local client = clients[1]
  if not client then
    return
  end
  local opts = { bufnr = buf, id = client.id }
  if client.name == "astro" then
    opts.formatting_options = { insertSpaces = true, tabSize = 2 }
  end
  vim.lsp.buf.format(opts)
end

-- Choose once per save, even when several LSP clients attach or restart.
local pending = {}
vim.api.nvim_create_autocmd("BufWritePre", {
  group = group,
  callback = function(ev)
    local buf = ev.buf
    pending[buf] = nil
    if vim.bo[buf].buftype ~= "" or ev.match ~= vim.api.nvim_buf_get_name(buf) then
      return
    end
    pending[buf] = project_command(buf)
    if pending[buf] then
      return
    end
    if vim.bo[buf].filetype == "json" and vim.fn.executable("jq") == 1 then
      format_json(buf)
    else
      format_lsp(buf)
    end
  end,
})

-- Package scripts operate on the saved file, not on stdin.
local running = {}
vim.api.nvim_create_autocmd("BufWritePost", {
  group = group,
  callback = function(ev)
    local job = pending[ev.buf]
    pending[ev.buf] = nil
    if not job then
      return
    end
    local buf = ev.buf
    if running[buf] then
      return
    end
    running[buf] = vim.system(
      job.cmd,
      { cwd = job.cwd, text = true },
      vim.schedule_wrap(function(result)
        running[buf] = nil
        if result.code ~= 0 then
          vim.notify(result.stderr ~= "" and result.stderr or result.stdout, vim.log.levels.ERROR)
        elseif vim.api.nvim_buf_is_loaded(buf) and not vim.bo[buf].modified then
          vim.cmd("checktime " .. buf)
        end
      end)
    )
  end,
})
