local group = vim.api.nvim_create_augroup("hyblm.editor", { clear = true })

-- Defer clipboard provider discovery until the UI is ready.
vim.api.nvim_create_autocmd("UIEnter", {
  group = group,
  callback = function()
    vim.o.clipboard = "unnamedplus"
  end,
})

vim.api.nvim_create_autocmd("TextYankPost", {
  group = group,
  desc = "Highlight yanked text",
  callback = function()
    vim.hl.hl_op()
  end,
})
