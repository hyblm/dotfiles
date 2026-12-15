vim.pack.add({ "https://github.com/nvim-mini/mini.nvim" })

require("mini.icons").setup()
require("mini.completion").setup()
require("mini.jump").setup()
require("mini.jump2d").setup()
require("mini.ai").setup()
require("mini.surround").setup()
require("mini.operators").setup()
require("mini.statusline").setup()
require("mini.indentscope").setup({ symbol = "│" })

require("mini.clue").setup({
  triggers = {
    { mode = "n", keys = "<Leader>" },
    { mode = "x", keys = "<Leader>" },
  },
  clues = {
    { mode = "n", keys = "<Leader>g", desc = "+Git" },
    { mode = "n", keys = "<Leader>h", desc = "+Hunks" },
    { mode = "n", keys = "<Leader>i", desc = "+AI" },
    { mode = "n", keys = "<Leader>s", desc = "+Search" },
    { mode = "n", keys = "<Leader>t", desc = "+Toggles" },
  },
  window = { delay = 300 },
})
