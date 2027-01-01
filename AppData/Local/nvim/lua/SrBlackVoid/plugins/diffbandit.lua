return {{
	"CoreyKaylor/diffbandit.nvim",
	build = ":DiffBandit native install",
	cmd = { "DiffBandit", "DiffBanditLaunch" },
	keys = {
		{ "<leader>Gdf", "<cmd>DiffBandit current<CR>", desc = "[G]it [D]iff file" },
		{ "<leader>GD", "<cmd>DiffBandit git<CR>", desc = "[G]it [D]iff repo" },
		{ "<leader>GC", "<cmd>DiffBandit commit<CR>", desc = "[G]it [C]ommit panel" },
	},
	opts = {},
}}
