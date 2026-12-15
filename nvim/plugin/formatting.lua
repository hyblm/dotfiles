local format_group = vim.api.nvim_create_augroup("hyblm.format", { clear = true })
local project_formatters = {}

local function find_package_json(bufnr)
  local path = vim.api.nvim_buf_get_name(bufnr)
  if path == "" then
    return
  end

  return vim.fs.find("package.json", {
    path = vim.fs.dirname(path),
    upward = true,
    type = "file",
  })[1]
end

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

local function project_format_command(bufnr)
  local package_json = find_package_json(bufnr)
  if not package_json then
    return
  end

  local ok, package = pcall(vim.json.decode, table.concat(vim.fn.readfile(package_json), "\n"))
  if not ok or not package.scripts or not package.scripts.format then
    return
  end

  local root = vim.fs.dirname(package_json)
  local manager = package_manager(root)
  return root, manager
end

local function use_project_formatter(bufnr)
  local root, manager = project_format_command(bufnr)
  if not root or not manager then
    return false
  end

  if project_formatters[root] then
    return true
  end
  project_formatters[root] = true

  vim.api.nvim_create_autocmd("BufWritePost", {
    group = format_group,
    pattern = "*",
    callback = function(args)
      local path = vim.api.nvim_buf_get_name(args.buf)
      if not vim.startswith(path, root .. "/") then
        return
      end
      if vim.b[args.buf].project_format_running then
        return
      end
      vim.b[args.buf].project_format_running = true

      local relative_path = vim.fs.relpath(root, path) or path
      local cmd = manager == "npm" and { manager, "run", "format", "--", relative_path }
        or { manager, "format", "--", relative_path }

      vim.system(cmd, { cwd = root, text = true }, function(result)
        vim.schedule(function()
          vim.b[args.buf].project_format_running = false
          if result.code == 0 then
            vim.cmd.checktime()
          else
            vim.notify(result.stderr ~= "" and result.stderr or result.stdout, vim.log.levels.ERROR)
          end
        end)
      end)
    end,
  })

  return true
end

vim.api.nvim_create_autocmd("LspAttach", {
  callback = function(args)
    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if not client then
      return
    end

    if client:supports_method("textDocument/formatting") and not use_project_formatter(args.buf) then
      vim.api.nvim_create_autocmd("BufWritePre", {
        group = format_group,
        buffer = args.buf,
        callback = function()
          local format_opts = { bufnr = args.buf, id = client.id }

          if client.name == "astro" then
            format_opts.formatting_options = {
              insertSpaces = true,
              tabSize = 2,
            }
          end

          vim.lsp.buf.format(format_opts)
        end,
      })
    end
  end,
})
