vim.pack.add({ "https://github.com/neovim/nvim-lspconfig" })
vim.lsp.enable({ "rust_analyzer", "stylua", "lua_ls", "clangd", "astro", "oxlint", "oxfmt", "ts_ls", "markdown_oxide" })

vim.keymap.set("n", "<leader>k", vim.lsp.buf.hover, { desc = "Hover documentation" })
vim.keymap.set("n", "<leader>r", vim.lsp.buf.rename, { desc = "Rename symbol" })
vim.keymap.set({ "n", "x" }, "<leader>a", vim.lsp.buf.code_action, { desc = "Code action" })
vim.keymap.set("n", "<leader>th", function()
  local filter = { bufnr = 0 }
  vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled(filter), filter)
end, { desc = "Toggle inlay hints" })

local group = vim.api.nvim_create_augroup("hyblm.lsp", { clear = true })
local highlights = vim.api.nvim_create_augroup("hyblm.references", { clear = true })

vim.api.nvim_create_autocmd("LspAttach", {
  group = group,
  callback = function(ev)
    local client = vim.lsp.get_client_by_id(ev.data.client_id)
    if not client then
      return
    end

    local function map(method, lhs, action, desc)
      if client:supports_method("textDocument/" .. method, ev.buf) then
        vim.keymap.set("n", lhs, action, { buffer = ev.buf, desc = desc })
      end
    end
    map("definition", "gd", vim.lsp.buf.definition, "Go to definition")
    map("declaration", "gD", vim.lsp.buf.declaration, "Go to declaration")
    map("typeDefinition", "gy", vim.lsp.buf.type_definition, "Go to type definition")

    if not client:supports_method("textDocument/documentHighlight", ev.buf) then
      return
    end
    vim.api.nvim_clear_autocmds({ group = highlights, buffer = ev.buf })
    vim.api.nvim_create_autocmd({ "CursorHold", "CursorHoldI" }, {
      group = highlights,
      buffer = ev.buf,
      callback = function()
        vim.lsp.buf.document_highlight()
      end,
    })
    vim.api.nvim_create_autocmd({ "CursorMoved", "CursorMovedI" }, {
      group = highlights,
      buffer = ev.buf,
      callback = function()
        vim.lsp.buf.clear_references()
      end,
    })
  end,
})

vim.api.nvim_create_autocmd("LspDetach", {
  group = group,
  callback = function(ev)
    for _, client in ipairs(vim.lsp.get_clients({ bufnr = ev.buf, method = "textDocument/documentHighlight" })) do
      if client.id ~= ev.data.client_id then
        return
      end
    end
    vim.api.nvim_clear_autocmds({ group = highlights, buffer = ev.buf })
    vim.api.nvim_buf_call(ev.buf, vim.lsp.buf.clear_references)
  end,
})
