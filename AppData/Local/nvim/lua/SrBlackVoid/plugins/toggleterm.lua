return {{
	'akinsho/toggleterm.nvim',
	keys = {
		{ '<leader>r', mode = 'v', function()
			require('SrBlackVoid.psmux').send_visual_lines()
		end, desc = '[R]un selection' },
		{ '<leader>tp', function()
			require('SrBlackVoid.psmux').pick_target()
		end, desc = '[T]arget [P]ane (psmux)' },
	},
	opts = {
		hide_numbers = true,
		autochdir = true,
		start_in_insert = true,
		auto_scroll = true,
		size = 15
	}
}}
