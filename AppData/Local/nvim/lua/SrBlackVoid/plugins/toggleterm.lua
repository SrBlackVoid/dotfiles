return {{
	'akinsho/toggleterm.nvim',
	cond = function()
		local ok, psmux = pcall(require, 'SrBlackVoid.psmux')
		return not (ok and psmux.is_active())
	end,
	keys = {
		{ '<leader>r', mode = 'v', '<cmd>ToggleTermSendVisualLines<CR>', desc = '[R]un selection' },
	},
	opts = {
		hide_numbers = true,
		autochdir = true,
		start_in_insert = true,
		auto_scroll = true,
		size = 15
	}
}}
