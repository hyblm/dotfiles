vim.g.mapleader = " "

require("hyblm.options")
require("hyblm.keymaps")

-- PLUGINS
--
-- See `:h :packadd`, `:h vim.pack`

vim.pack.add({
  -- Colorscheme
  "https://github.com/zenbones-theme/zenbones.nvim",
  "https://github.com/rktjmp/lush.nvim",
})

vim.cmd.colorscheme("zenbones")

-- Add the "nohlsearch" package to automatically disable search highlighting after
-- 'updatetime' and when going to insert mode.
vim.cmd("packadd! nohlsearch")
