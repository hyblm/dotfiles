vim.pack.add({ "https://github.com/ibhagwan/fzf-lua" })

local fzf = require("fzf-lua")
fzf.setup({ fzf_colors = true })

local function picker(keys, action, desc, mode)
  vim.keymap.set(mode or "n", "<leader>" .. keys, function()
    action()
  end, { desc = desc })
end

picker("g<leader>", fzf.git_diff, "Git changes")

picker("sf", fzf.files, "Find files")
picker("sb", fzf.buffers, "Find buffers")
picker("sT", fzf.tabs, "Find tabs")
picker("sj", fzf.jumps, "Find jumps")
picker("sC", fzf.changes, "Change list")
picker("sg", fzf.live_grep, "Live grep")
picker("sz", fzf.zoxide, "Jump to directory")
picker("sh", fzf.helptags, "Help tags")
picker("sp", fzf.builtin, "All pickers")

picker("ss", fzf.lsp_document_symbols, "Document symbols")
picker("sS", fzf.lsp_workspace_symbols, "Workspace symbols")
picker("sR", fzf.lsp_references, "References")
picker("sd", fzf.diagnostics_document, "Document diagnostics")
picker("sD", fzf.diagnostics_workspace, "Workspace diagnostics")

picker("sk", fzf.keymaps, "Keymaps")
picker("sc", fzf.commands, "Commands")
picker("sr", fzf.resume, "Resume search")
picker("s.", fzf.oldfiles, "Recent files")
picker("sw", fzf.grep_cword, "Search word under cursor")
picker("sw", fzf.grep_visual, "Search selection", "x")
picker("sn", function()
  fzf.files({ cwd = vim.fn.stdpath("config"), follow = true })
end, "Neovim config")
