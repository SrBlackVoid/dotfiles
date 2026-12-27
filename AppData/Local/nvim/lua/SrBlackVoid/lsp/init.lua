local M = {}

local function make_capabilities()
	local caps = require("blink.cmp").get_lsp_capabilities()

	-- UFO folding support
	caps.textDocument.foldingRange = {
		dynamicRegistration = false,
		lineFoldingOnly = true,
	}

	return caps
end

local function normalize_path(path)
	path = vim.fs.normalize(path or "")
	if vim.fn.has("win32") == 1 then
		return path:lower()
	end
	return path
end

local function lsp_references(document_only)
	local current_file = normalize_path(vim.api.nvim_buf_get_name(0))
	local current_line = vim.api.nvim_win_get_cursor(0)[1]

	vim.lsp.buf.references(nil, {
		on_list = function(res)
			local items = res.items or {}
			if document_only then
				items = vim.tbl_filter(function(item)
					return item.filename and normalize_path(item.filename) == current_file
				end, items)
			end

			if #items == 0 then
				vim.notify(document_only and "No references found in current file" or "No references found", vim.log.levels.INFO)
				return
			end

			if #items == 1 and items[1].lnum == current_line and items[1].filename and normalize_path(items[1].filename) == current_file then
				vim.notify(document_only and "No other references in current file" or "No other references found", vim.log.levels.INFO)
				return
			end

			local pickers = require("telescope.pickers")
			local finders = require("telescope.finders")
			local conf = require("telescope.config").values
			local make_entry = require("telescope.make_entry")

			pickers.new({}, {
				prompt_title = document_only and "Document References" or "Workspace References",
				finder = finders.new_table({
					results = items,
					entry_maker = make_entry.gen_from_quickfix({ trim_text = true }),
				}),
				previewer = conf.qflist_previewer({}),
				sorter = conf.generic_sorter({}),
				push_cursor_on_edit = true,
				push_tagstack_on_edit = true,
			}):find()
		end,
	})
end

local function setup_attach()
	local highlight_augroup = vim.api.nvim_create_augroup("srblackvoid-lsp-highlight", { clear = false })

	vim.api.nvim_create_autocmd("LspDetach", {
		group = vim.api.nvim_create_augroup("srblackvoid-lsp-detach", { clear = true }),
		callback = function(event)
			vim.lsp.buf.clear_references()
			vim.api.nvim_clear_autocmds({ group = highlight_augroup, buffer = event.buf })
		end,
	})

	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("srblackvoid-lsp-attach", { clear = true }),
		callback = function(event)
			local buf = event.buf

			local function map(lhs, rhs, desc)
				vim.keymap.set("n", lhs, rhs, { buffer = buf, desc = "LSP: " .. desc })
			end

			map("K", vim.lsp.buf.hover, "Hover")
			map("gd", vim.lsp.buf.definition, "Definition")
			map("gD", vim.lsp.buf.declaration, "Declaration")
			map("go", vim.lsp.buf.type_definition, "Type Definition")
			map("gs", vim.lsp.buf.signature_help, "Signature Help")
			map("<F2>", vim.lsp.buf.rename, "Rename")
			map("<F4>", vim.lsp.buf.code_action, "Code Action")

			-- Telescope (lazy-safe)
			map("<leader>ds", function()
				require("telescope.builtin").lsp_document_symbols()
			end, "Document Symbols")

			map("gr", function() lsp_references(true) end, "[G]oto [R]eferences (Document)")
			map("gR", function() lsp_references(false) end, "[G]oto [R]eferences (Workspace)")

			-- Jump to the implementation of the word under your cursor.
			--  Useful when your language has ways of declaring types without an actual implementation.
			map('gI', require('telescope.builtin').lsp_implementations, '[G]oto [I]mplementation')

			-- Fuzzy find all the symbols in your current workspace
			--  Similar to document symbols, except searches over your whole project.
			map('<leader>ws', require('telescope.builtin').lsp_dynamic_workspace_symbols, '[W]orkspace [S]ymbols')

			-- The following two autocommands are used to highlight references of the
			-- word under your cursor when your cursor rests there for a little while.
			--    See `:help CursorHold` for information about when this is executed
			--
			-- When you move your cursor, the highlights will be cleared (the second autocommand).
			local client = vim.lsp.get_client_by_id(event.data.client_id)
			if client and client.server_capabilities.documentHighlightProvider then
				vim.api.nvim_clear_autocmds({ group = highlight_augroup, buffer = event.buf })

				vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
					group = highlight_augroup,
					buffer = event.buf,
					callback = vim.lsp.buf.document_highlight,
				})

				vim.api.nvim_create_autocmd({ 'CursorMoved', 'CursorMovedI'}, {
					group = highlight_augroup,
					buffer = event.buf,
					callback = vim.lsp.buf.clear_references,
				})
			end
		end,
	})
end

function M.setup(opts)
	opts = opts or {}
	local servers = opts.servers or {}

	-- Set .ps1xml files to use xml filetype for lemminx LSP
	vim.filetype.add({ extension = { ps1xml = "xml" } })

	local capabilities = make_capabilities()

	require("mason").setup()

	require("mason-lspconfig").setup({
		ensure_installed = {},

		handlers = {
			function(server_name)
				require("lspconfig")[server_name].setup(
					vim.tbl_deep_extend("force", {
						capabilities = capabilities,
					}, servers[server_name] or {})
				)
			end,
		},
	})

	setup_attach()
end

return M
