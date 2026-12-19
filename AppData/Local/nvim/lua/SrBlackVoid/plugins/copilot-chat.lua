local model_value = require("SrBlackVoid.config.local").copilotChat_model
local cache = { global = nil, files = {} }

local function read_file(path)
	if vim.fn.filereadable(path) == 1 then
		return table.concat(vim.fn.readfile(path), "\n")
	end
end

local function load_instructions()
	local home = vim.env.COPILOT_HOME
	if not home or home == "" then
		home = vim.fn.expand("~/.copilot")
	end
	cache.global, cache.files = nil, {}
	local global = read_file(home .. "/copilot-instructions.md")
	if global and vim.trim(global) ~= "" then
		cache.global = vim.trim(global)
	end
	for _, path in ipairs(vim.fn.globpath(home .. "/instructions", "**/*.instructions.md", false, true)) do
		local content = read_file(path)
		if content then
			content = content:gsub("\r\n", "\n")
			local frontmatter, body = content:match("^%-%-%-\n(.-)\n%-%-%-\n?(.*)$")
			local apply_to = frontmatter and frontmatter:match("applyTo:%s*([^\n]+)")
			local exts = nil
			if apply_to then
				exts = {}
				for ext in apply_to:gmatch("%.([%w_%-]+)") do
					exts[ext:lower()] = true
				end
			end
			body = vim.trim(body or content)
			if body ~= "" then
				table.insert(cache.files, { exts = exts, body = body })
			end
		end
	end
end

local function system_prompt(source)
	local ok, prompts = pcall(require, "CopilotChat.config.prompts")
	local base = (ok and prompts.COPILOT_INSTRUCTIONS and prompts.COPILOT_INSTRUCTIONS.system_prompt)
		or "COPILOT_INSTRUCTIONS"
	local parts = { vim.trim(base) }
	if cache.global then
		table.insert(parts, cache.global)
	end
	local bufnr = type(source) == "table" and source.bufnr or vim.api.nvim_get_current_buf()
	local ext = ""
	if bufnr and vim.api.nvim_buf_is_valid(bufnr) then
		ext = vim.fn.fnamemodify(vim.api.nvim_buf_get_name(bufnr), ":e"):lower()
	end
	for _, item in ipairs(cache.files) do
		if not item.exts or item.exts[ext] then
			table.insert(parts, item.body)
		end
	end
	return table.concat(parts, "\n\n")
end

return {{
	"CopilotC-Nvim/CopilotChat.nvim",
	dependencies = {
		{ "zbirenbaum/copilot.lua" },
		{ "nvim-lua/plenary.nvim" },
	},
	keys = {
		{"<leader>ce", "<cmd>CopilotChatExplain<cr>", desc = "[C]opilotChat - [E]xplain code" },
		{"<leader>ct", "<cmd>CopilotChatTests<cr>", desc = "[C]opilotChat - Generate [T]ests" },
		{"<leader>cr", "<cmd>CopilotChatReview<cr>", desc = "[C]opilotChat - [R]eview code" },
		{"<leader>ca", "<cmd>CopilotChatReview<cr>", desc = "[C]opilotChat - [R]eview code" },
		{"<leader>cc", "<cmd>CopilotChatToggle<cr>", desc = "[C]opilot [C]hat" },
	},
	opts = {
		debug = false,
		model = model_value,
		system_prompt = system_prompt,
	},
	config = function(_, opts)
		load_instructions()
		require("CopilotChat").setup(opts)
		local prompts = require("CopilotChat.prompts")
		local resolve_prompt = prompts.resolve_prompt
		prompts.resolve_prompt = function(prompt, config)
			config = vim.tbl_extend("force", {}, config or {})
			local current = config.system_prompt or require("CopilotChat").config.system_prompt
			if type(current) == "function" then
				config.system_prompt = current(require("CopilotChat").chat:get_source())
			end
			return resolve_prompt(prompt, config)
		end
	end,
}}
