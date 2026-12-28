return {{
	'ryanmsnyder/toggleterm-manager.nvim',
	cond = function()
		local ok, psmux = pcall(require, 'SrBlackVoid.psmux')
		return not (ok and psmux.is_active())
	end,
	dependencies = {
		'akinsho/toggleterm.nvim',
		'nvim-telescope/telescope.nvim',
		'nvim-lua/plenary.nvim',
	},
	keys = {
		{'<leader>tt',':Telescope toggleterm_manager<CR>', desc = "[T]oggleterm Manager"},
	},
	opts = {},
}}
