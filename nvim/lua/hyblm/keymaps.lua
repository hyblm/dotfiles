local map = vim.keymap.set

map("n", "<leader>xx", ":.lua<CR>", { desc = "Evaluate current line as Lua" })
map("x", "<leader>x", ":lua<CR>", { desc = "Evaluate selection as Lua" })
map("n", "<A-[>", "<cmd>tabprevious<CR>", { desc = "Previous tab" })
map("n", "<A-]>", "<cmd>tabnext<CR>", { desc = "Next tab" })
map("t", "<Esc>", "<C-\\><C-n>", { desc = "Exit terminal mode" })

for key, direction in pairs({ h = "left", j = "down", k = "up", l = "right" }) do
  local lhs = "<A-" .. key .. ">"
  local opts = { desc = "Focus window " .. direction }
  map("n", lhs, "<C-w>" .. key, opts)
  map({ "t", "i" }, lhs, "<C-\\><C-n><C-w>" .. key, opts)
end

-- Inspired by Greg Hurrell Vim screencast #2: https://youtu.be/oqYQ7IeDs0E?si=4hi3_yeqi-vdpLGB
map("n", "<S-Tab>", "za", { desc = "Toggle fold" })

local function qf_next()
  if not pcall(vim.cmd.cnext) then
    vim.cmd.cfirst()
  end
end

local function qf_prev()
  if not pcall(vim.cmd.cprevious) then
    vim.cmd.clast()
  end
end

map("n", "]q", qf_next, { desc = "Next quickfix item, wrapping" })
map("n", "[q", qf_prev, { desc = "Previous quickfix item, wrapping" })
map("n", "<M-n>", qf_next, { desc = "Next quickfix item, wrapping" })
map("n", "<M-p>", qf_prev, { desc = "Previous quickfix item, wrapping" })

-- Helix compatibility
map("n", "gh", "^", { desc = "First nonblank character" })
map("n", "gn", "<cmd>bnext<CR>", { desc = "Next buffer" })
map("n", "gp", "<cmd>bprev<CR>", { desc = "Previous buffer" })
map("n", "gl", "$", { desc = "End of line" })
map("n", "ge", "G", { desc = "End of file" })
map("n", "ga", "<C-^>", { desc = "Alternate buffer" })
map("n", "<leader>c", "gcc", { remap = true, desc = "Comment line" })
map("n", "<M-c>", "gcc", { remap = true, desc = "Comment line" })
