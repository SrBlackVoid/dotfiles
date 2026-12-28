vim.g.in_psmux = vim.env.TMUX ~= nil and vim.fn.executable("psmux") == 1

-- Turn on line numbering
vim.opt.number = true
vim.opt.relativenumber = true

-- Sync clipboard between OS and NeoVim.
vim.opt.clipboard = 'unnamedplus'

-- Save undo history
vim.opt.undofile = true

-- Case-insensitive searching unless explicitly defined
vim.opt.ignorecase = true
vim.opt.smartcase = true

-- Configure how new splits should be opened
vim.opt.splitright = true
vim.opt.splitbelow = true

-- Show which line your cursor is on
vim.opt.cursorline = true

-- Faster CursorHold for LSP document highlights
vim.opt.updatetime = 250

-- Set cursor color (used in con)
vim.api.nvim_set_hl(0, 'Cursor', { fg = '#ff00ff', bg = '#000000' })

-- Set tab spacing
vim.opt.tabstop = 4
vim.opt.shiftwidth = 4

-- Prompt for setting tab spacing on a specific buffer
vim.keymap.set('n', '<leader>T', function()
	vim.ui.input({ prompt = 'Set tab spacing: ', default = vim.bo.tabstop }, function(input)
		if input then
			local spaces = tonumber(input)
			if spaces and spaces > 0 then
				vim.bo.tabstop = spaces
				vim.bo.shiftwidth = spaces
				vim.bo.softtabstop = spaces
				vim.notify('Tab spacing set to ' .. spaces, vim.log.levels.INFO)
			else
				vim.notify('Invalid number', vim.log.levels.ERROR)
			end
		end
	end)
end, { desc = '[T]ab spacing for current buffer' })

-- Minimal # of screen lines to keep above/below the cursor
vim.opt.scrolloff = 10

-- Set highlight on search
vim.opt.hlsearch = true

-- Concealing hidden text chars
vim.opt.conceallevel = 2

-- Show inline diagnostics
vim.diagnostic.config({
	virtual_text = true,
})

-- Highlight when yanking text
vim.api.nvim_create_autocmd('TextYankPost', {
  desc = 'Highlight when yanking (copying) text',
  group = vim.api.nvim_create_augroup('kickstart-highlight-yank', { clear = true }),
  callback = function()
    vim.highlight.on_yank()
  end,
})

--Set default terminal to PowerShell
vim.g.terminal_emulator='pwsh'

--Set shell to PowerShell 7
vim.o.shell = 'pwsh'
local powershell_options = {
	shell = "pwsh", --TODO: Figure out option to switch between pwsh and powershell
	shellcmdflag = "-NoLogo -NoProfile -ExecutionPolicy RemoteSigned -Command [Console]::InputEncoding=[Console]::OutputEncoding=[System.Text.Encoding]::UTF8;",
	shellredir = "-RedirectStandardOutput %s -NoNewWindow -Wait",
	shellpipe = "2>&1 | Out-File -Encoding UTF8 %s; exit $LastExitCode",
	shellquote = "",
	shellxquote = "",
}

for option, value in pairs(powershell_options) do
	vim.opt[option] = value
end

vim.opt.colorcolumn = '80'
