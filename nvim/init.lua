vim.g.mapleader = " "

require("hyblm.options")
require("hyblm.keymaps")

vim.pack.add({
  -- Colorscheme
  "https://github.com/zenbones-theme/zenbones.nvim",
  "https://github.com/rktjmp/lush.nvim",
})

vim.cmd.colorscheme("zenbones")

vim.cmd("packadd! nohlsearch")
