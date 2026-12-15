local group = vim.api.nvim_create_augroup("hyblm.editor", { clear = true })

-- Defer clipboard provider discovery until the UI is ready.
vim.api.nvim_create_autocmd("UIEnter", {
  group = group,
  callback = function()
    vim.o.clipboard = "unnamedplus"
  end,
})

-- Nvright's preview is global; remember it per tab and hide it when leaving.
vim.api.nvim_create_autocmd("TabLeave", {
  group = group,
  callback = function()
    local preview = _G.nvright_preview
    vim.t.nvright_preview_buf = preview and preview.open and preview.buf or nil
    if vim.t.nvright_preview_buf then preview.toggle(false) end
  end,
})

vim.api.nvim_create_autocmd("TabEnter", {
  group = group,
  callback = function()
    local buf = vim.t.nvright_preview_buf
    vim.t.nvright_preview_buf = nil
    local preview = _G.nvright_preview
    if preview and buf and vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_call(buf, function() preview.toggle(true) end)
    end
  end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  desc = "Highlight yanked text",
  callback = function()
    vim.hl.hl_op()
  end,
})
