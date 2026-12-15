-- OPTIONS
-- For more options, you can see `:h option-list`
-- To see documentation for an option, you can use `:h 'optionname'`, for example `:h 'number'`
-- (Note the single quotes)

vim.o.undofile = true
vim.o.smoothscroll = true
vim.o.expandtab = true

vim.o.shiftwidth = 4
vim.o.tabstop = 4
vim.o.ignorecase = true -- Case-insensitive searching UNLESS \C or one or more capital letters in the search term
vim.o.smartcase = true
vim.o.cursorline = true -- Highlight the line where the cursor is on.
vim.o.cursorcolumn = true -- Highlight the line where the cursor is on.
vim.o.scrolloff = 10 -- Keep this many screen lines above/below the cursor.
vim.o.list = true -- Show <tab> and trailing spaces.
vim.o.listchars = "tab:» ,trail:•" -- Show <tab> and trailing spaces.
vim.o.breakindent = true -- Keep soft-wrapped lines aligned with their original indentation.
vim.o.breakindentopt = "sbr" -- Show the soft-wrap indicator before indentation.
vim.o.showbreak = "↪ " -- Visual indicator at the start of soft-wrapped lines.
vim.o.signcolumn = "yes"

-- folding inspired by https://youtu.be/89A0IMvB6z8?si=drwMXkxonBAGKQzd
vim.o.foldlevelstart = 99
vim.o.foldmethod = "indent"
vim.o.foldminlines = 0

-- If performing an operation that would fail due to unsaved changes in the buffer (like `:q`),
-- instead raise a dialog asking if you wish to save the current file(s). See `:h 'confirm'`
vim.o.confirm = true

require("vim._core.ui2").enable()
