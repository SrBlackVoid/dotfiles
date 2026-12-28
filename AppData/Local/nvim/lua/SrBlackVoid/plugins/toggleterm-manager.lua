return {{
	'ryanmsnyder/toggleterm-manager.nvim',
	cond = not vim.g.in_psmux,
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
