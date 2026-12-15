vim.pack.add({
  "https://github.com/nvim-mini/mini.completion",
  "https://github.com/nvim-mini/mini.ai",
  "https://github.com/nvim-mini/mini.jump",
  "https://github.com/nvim-mini/mini.jump2d",
  "https://github.com/nvim-mini/mini.surround",
  "https://github.com/nvim-mini/mini.operators",
  "https://github.com/nvim-mini/mini.icons",
})

require("mini.completion").setup({})
require("mini.jump").setup({})
require("mini.jump2d").setup({})
require("mini.ai").setup({})
require("mini.surround").setup({})
require("mini.operators").setup({})
require("mini.icons").setup({})
