vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

--Open up plugin manager
vim.keymap.set("n", "<leader>l", ":Lazy<CR>", { desc = "[L]azy.nvim"})

-- Move between windows easier
vim.keymap.set('n', '<C-h>', '<C-w><C-h>', { desc = 'Move focus to the left window' })
vim.keymap.set('n', '<C-l>', '<C-w><C-l>', { desc = 'Move focus to the right window' })
vim.keymap.set('n', '<C-j>', '<C-w><C-j>', { desc = 'Move focus to the lower window' })
vim.keymap.set('n', '<C-k>', '<C-w><C-k>', { desc = 'Move focus to the upper window' })

-- Resize windows easier
vim.keymap.set('n', '<C-Up>', ":resize -2<CR>")
vim.keymap.set('n', '<C-Down>', ":resize +2<CR>")
vim.keymap.set('n', '<C-Left>', ":vertical resize -2<CR>")
vim.keymap.set('n', '<C-Right>', ":vertical resize +2<CR>")

--Remap word deletion during insert mode (not currently working)
vim.keymap.set('i', '<C-H>', '<C-W>', { desc = 'Full word deletion' })

--Quickly clear highlighting
vim.keymap.set('n', '<leader>h', vim.cmd.noh, { desc = 'Clear [H]ighlighting'})

--Exit terminal mode with Esc
vim.keymap.set('t', '<C-\\>', '<C-\\><C-n>', { desc = 'Exit Terminal with Esc' } )

do
	local ok, psmux = pcall(require, "SrBlackVoid.psmux")
	if ok and psmux.is_active() then
		vim.keymap.set("v", "<leader>r", psmux.send_visual_lines, { desc = "[R]un selection" })
		vim.keymap.set("n", "<leader>tp", psmux.pick_target, { desc = "[T]arget [P]ane (psmux)" })
		vim.keymap.set("n", "<leader>tn", psmux.new_pane, { desc = "[T]erminal [N]ew pane (psmux)" })
	end
end
