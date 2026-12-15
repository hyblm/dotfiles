vim.pack.add({
  "https://github.com/nvim-treesitter/nvim-treesitter",
  "https://github.com/nvim-treesitter/nvim-treesitter-textobjects",
})

local langs = { "rust", "lua", "javascript", "typescript", "c", "zig", "asm" }
require("nvim-treesitter").install(langs)

vim.api.nvim_create_autocmd("FileType", {
  group = vim.api.nvim_create_augroup("hyblm.treesitter", { clear = true }),
  pattern = langs,
  callback = function(ev)
    vim.treesitter.start(ev.buf, ev.match)
  end,
})

vim.g.no_plugin_maps = true
require("nvim-treesitter-textobjects").setup({})
