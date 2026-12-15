vim.o.undofile = true
vim.o.confirm = true
vim.o.updatetime = 250
vim.o.timeoutlen = 300
vim.o.splitright = true
vim.o.splitbelow = true
vim.o.inccommand = "split"
vim.o.ignorecase = true
vim.o.smartcase = true

vim.o.expandtab = true
vim.o.shiftwidth = 4
vim.o.tabstop = 4
vim.o.list = true
vim.opt.listchars = { tab = "» ", trail = "•", nbsp = "␣" }

vim.o.smoothscroll = true
vim.o.scrolloff = 10
vim.o.cursorline = true
vim.o.cursorcolumn = true
vim.o.signcolumn = "yes"
vim.o.breakindent = true
vim.o.breakindentopt = "sbr"
vim.o.showbreak = "↪ "

-- Folding inspired by https://youtu.be/89A0IMvB6z8?si=drwMXkxonBAGKQzd
vim.o.foldlevelstart = 99
vim.o.foldmethod = "indent"
vim.o.foldminlines = 0

require("vim._core.ui2").enable()
