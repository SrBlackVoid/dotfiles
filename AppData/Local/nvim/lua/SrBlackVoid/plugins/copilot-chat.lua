local model_value = require("SrBlackVoid.config.local").copilotChat_model

local function normalize_path(path)
	if not path or path == "" then
		return ""
	end

	return (path:gsub("\\", "/"))
end

local function trim(value)
	return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function strip_quotes(value)
	local quoted = value:match("^\"(.*)\"$") or value:match("^'(.*)'$")
	if quoted then
		return quoted
	end

	return value
end

local function read_file(path)
	if vim.fn.filereadable(path) ~= 1 then
		return nil
	end

	local ok, lines = pcall(vim.fn.readfile, path)
	if not ok or type(lines) ~= "table" then
		return nil
	end

	return table.concat(lines, "\n")
end

local function split_frontmatter(content)
	if not content or content == "" then
		return nil, ""
	end

	local normalized = content:gsub("\r\n", "\n")
	local frontmatter, body = normalized:match("^%-%-%-\n(.-)\n%-%-%-\n?(.*)$")
	if frontmatter then
		return frontmatter, body or ""
	end

	return nil, normalized
end

local function parse_apply_to(frontmatter)
	if not frontmatter then
		return nil
	end

	local raw = frontmatter:match("applyTo:%s*([^\n]+)")
	if not raw then
		return nil
	end

	raw = strip_quotes(trim(raw))
	if raw == "" then
		return nil
	end

	local patterns = {}
	for part in (raw .. ","):gmatch("(.-),") do
		local pattern = strip_quotes(trim(part))
		if pattern ~= "" then
			table.insert(patterns, pattern)
		end
	end

	if #patterns == 0 then
		return nil
	end

	return patterns
end

local function glob_match(path, glob)
	local function match_from(path_index, glob_index)
		while glob_index <= #glob do
			local glob_char = glob:sub(glob_index, glob_index)
			if glob_char == "*" then
				local is_double = glob:sub(glob_index + 1, glob_index + 1) == "*"
				if is_double then
					glob_index = glob_index + 2
					if glob:sub(glob_index, glob_index) == "/" then
						glob_index = glob_index + 1
						if match_from(path_index, glob_index) then
							return true
						end
						for i = path_index, #path do
							if path:sub(i, i) == "/" and match_from(i + 1, glob_index) then
								return true
							end
						end
						return false
					end

					if glob_index > #glob then
						return true
					end

					for i = path_index, #path + 1 do
						if match_from(i, glob_index) then
							return true
						end
					end
					return false
				end

				glob_index = glob_index + 1
				if match_from(path_index, glob_index) then
					return true
				end
				while path_index <= #path and path:sub(path_index, path_index) ~= "/" do
					path_index = path_index + 1
					if match_from(path_index, glob_index) then
						return true
					end
				end
				return false
			elseif glob_char == "?" then
				if path_index > #path or path:sub(path_index, path_index) == "/" then
					return false
				end
				path_index = path_index + 1
				glob_index = glob_index + 1
			else
				if path_index > #path or path:sub(path_index, path_index) ~= glob_char then
					return false
				end
				path_index = path_index + 1
				glob_index = glob_index + 1
			end
		end

		return path_index > #path
	end

	return match_from(1, 1)
end

local function path_matches_glob(path, glob)
	local normalized_path = normalize_path(path):lower()
	local normalized_glob = normalize_path(glob):lower()
	if normalized_path == "" or normalized_glob == "" then
		return false
	end

	if glob_match(normalized_path, normalized_glob) then
		return true
	end

	-- Patterns without a slash, such as *.ps1, also match the file name.
	if not normalized_glob:find("/", 1, true) then
		local basename = normalized_path:match("([^/]+)$") or normalized_path
		return glob_match(basename, normalized_glob)
	end

	return false
end

local function instruction_matches(patterns, path)
	if not patterns then
		return true
	end

	if not path or path == "" then
		return false
	end

	for _, pattern in ipairs(patterns) do
		if path_matches_glob(path, pattern) then
			return true
		end
	end

	return false
end

local function copilot_home()
	local configured = vim.env.COPILOT_HOME
	if configured and configured ~= "" then
		return configured
	end

	return vim.fn.expand("~/.copilot")
end

local function is_chat_buffer(bufnr)
	if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
		return false
	end

	local filetype = vim.bo[bufnr].filetype
	if filetype == "copilot-chat" then
		return true
	end

	local name = normalize_path(vim.api.nvim_buf_get_name(bufnr)):lower()
	return name:find("copilot%-chat", 1, false) ~= nil
end

local function resolve_target_bufnr(source)
	local bufnr = nil
	if type(source) == "table" and source.bufnr then
		bufnr = source.bufnr
	else
		bufnr = vim.api.nvim_get_current_buf()
	end

	if not bufnr or not vim.api.nvim_buf_is_valid(bufnr) then
		return nil
	end

	if not is_chat_buffer(bufnr) then
		return bufnr
	end

	if type(source) == "table" and source.bufnr and not is_chat_buffer(source.bufnr) then
		return source.bufnr
	end

	local ok, chat = pcall(require, "CopilotChat")
	if ok and chat.chat and chat.chat.get_source then
		local chat_source = chat.chat:get_source()
		if chat_source and chat_source.bufnr and vim.api.nvim_buf_is_valid(chat_source.bufnr)
			and not is_chat_buffer(chat_source.bufnr) then
			return chat_source.bufnr
		end
	end

	local alternate = vim.fn.bufnr("#")
	if alternate > 0 and vim.api.nvim_buf_is_valid(alternate) and not is_chat_buffer(alternate) then
		return alternate
	end

	return nil
end

local function target_path(source)
	local bufnr = resolve_target_bufnr(source)
	if not bufnr then
		return ""
	end

	return normalize_path(vim.api.nvim_buf_get_name(bufnr))
end

local function base_system_prompt()
	local ok, prompts = pcall(require, "CopilotChat.config.prompts")
	if ok and type(prompts) == "table" and prompts.COPILOT_INSTRUCTIONS then
		local instructions = prompts.COPILOT_INSTRUCTIONS
		if type(instructions) == "table" and type(instructions.system_prompt) == "string" then
			return instructions.system_prompt
		end
		if type(instructions) == "string" then
			return instructions
		end
	end

	local chat_ok, chat = pcall(require, "CopilotChat")
	if chat_ok and type(chat.prompts) == "function" then
		local prompts_ok, chat_prompts = pcall(chat.prompts)
		if prompts_ok and type(chat_prompts) == "table" and chat_prompts.COPILOT_INSTRUCTIONS then
			local instructions = chat_prompts.COPILOT_INSTRUCTIONS
			if type(instructions) == "table" and type(instructions.system_prompt) == "string" then
				return instructions.system_prompt
			end
			if type(instructions) == "string" then
				return instructions
			end
		end
	end

	return "COPILOT_INSTRUCTIONS"
end

local function append_instruction(parts, content, path)
	local frontmatter, body = split_frontmatter(content)
	local patterns = parse_apply_to(frontmatter)
	if not instruction_matches(patterns, path) then
		return
	end

	body = trim(body or "")
	if body == "" then
		return
	end

	table.insert(parts, body)
end

local function collect_instruction_files(home)
	local files = {}
	local global_file = home .. "/copilot-instructions.md"
	if vim.fn.filereadable(global_file) == 1 then
		table.insert(files, global_file)
	end

	local instructions_dir = home .. "/instructions"
	if vim.fn.isdirectory(instructions_dir) == 1 then
		local matches = vim.fn.globpath(instructions_dir, "**/*.instructions.md", false, true)
		if type(matches) == "table" then
			table.sort(matches)
			for _, path in ipairs(matches) do
				table.insert(files, path)
			end
		end
	end

	return files
end

local function build_system_prompt(source)
	local parts = { trim(base_system_prompt()) }
	local home = copilot_home()
	if not home or home == "" or vim.fn.isdirectory(home) ~= 1 then
		return table.concat(parts, "\n\n")
	end

	local path = target_path(source)
	for _, file in ipairs(collect_instruction_files(home)) do
		local content = read_file(file)
		if content then
			append_instruction(parts, content, path)
		end
	end

	return table.concat(parts, "\n\n")
end

local function ensure_function_system_prompt()
	local ok, prompts = pcall(require, "CopilotChat.prompts")
	if not ok or type(prompts) ~= "table" or type(prompts.resolve_prompt) ~= "function" then
		return
	end

	if prompts.__srblackvoid_system_prompt_wrapped then
		return
	end

	local original = prompts.resolve_prompt
	prompts.resolve_prompt = function(prompt, config)
		config = vim.tbl_extend("force", {}, config or {})
		local system_prompt = config.system_prompt
		if system_prompt == nil then
			local chat_ok, chat = pcall(require, "CopilotChat")
			if chat_ok and chat.config then
				system_prompt = chat.config.system_prompt
			end
		end

		if type(system_prompt) == "function" then
			local source = nil
			local chat_ok, chat = pcall(require, "CopilotChat")
			if chat_ok and chat.chat and chat.chat.get_source then
				source = chat.chat:get_source()
			end
			config.system_prompt = system_prompt(source)
		end

		return original(prompt, config)
	end
	prompts.__srblackvoid_system_prompt_wrapped = true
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
		system_prompt = function(...)
			return build_system_prompt(...)
		end,
	},
	config = function(_, opts)
		require("CopilotChat").setup(opts)
		ensure_function_system_prompt()
	end,
}}
