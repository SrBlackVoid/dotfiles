local M = {}

local target_pane = nil

local function in_psmux()
	return vim.env.TMUX ~= nil and vim.env.TMUX ~= "" and vim.fn.executable("psmux") == 1
end

local function run(...)
	local out = vim.fn.system({ "psmux", ... })
	return out, vim.v.shell_error
end

local function is_current_pane(id, active)
	if vim.env.TMUX_PANE and vim.env.TMUX_PANE ~= "" then
		return id == vim.env.TMUX_PANE
	end
	return active == "1"
end

local function list_other_panes()
	local out, err = run("list-panes", "-F", "#{pane_id}\t#{pane_index}\t#{pane_active}\t#{pane_current_command}")
	if err ~= 0 then
		return {}
	end

	local panes = {}
	for line in out:gmatch("[^\r\n]+") do
		local id, index, active, command = line:match("^([^\t]*)\t([^\t]*)\t([^\t]*)\t(.*)$")
		if id and not is_current_pane(id, active) then
			panes[#panes + 1] = { id = id, index = index, command = command }
		end
	end
	return panes
end

local function pane_exists(panes, pane_id)
	for _, pane in ipairs(panes) do
		if pane.id == pane_id then
			return true
		end
	end
	return false
end

local function select_pane(panes, cb)
	vim.ui.select(panes, {
		prompt = "Target psmux pane:",
		format_item = function(pane)
			return string.format("%s  %s  %s", pane.index, pane.command, pane.id)
		end,
	}, function(choice)
		if choice then
			target_pane = choice.id
			cb(choice.id)
		end
	end)
end

local function create_pane()
	local before = {}
	for _, pane in ipairs(list_other_panes()) do
		before[pane.id] = true
	end

	local out, err = run("split-window", "-v", "-d", "-P", "-F", "#{pane_id}")
	local id = vim.trim(out or "")
	if err == 0 and id:match("^%%%d+$") then
		return id
	end

	for _, pane in ipairs(list_other_panes()) do
		if not before[pane.id] then
			return pane.id
		end
	end
end

local function resolve_target(cb)
	local panes = list_other_panes()

	if target_pane then
		if pane_exists(panes, target_pane) then
			cb(target_pane)
			return
		end
		target_pane = nil
	end

	if #panes == 0 then
		local id = create_pane()
		if not id then
			vim.notify("Failed to create psmux pane", vim.log.levels.ERROR)
			return
		end
		target_pane = id
		cb(id)
		return
	end

	if #panes == 1 then
		target_pane = panes[1].id
		cb(target_pane)
		return
	end

	select_pane(panes, cb)
end

local function send_text(pane_id, text)
	local _, err = run("set-buffer", "-b", "nvim-send", "--", text)
	if err ~= 0 then
		vim.notify("psmux set-buffer failed", vim.log.levels.ERROR)
		return
	end

	_, err = run("paste-buffer", "-p", "-d", "-b", "nvim-send", "-t", pane_id)
	if err ~= 0 then
		vim.notify("psmux paste-buffer failed", vim.log.levels.ERROR)
		return
	end

	_, err = run("send-keys", "-t", pane_id, "Enter")
	if err ~= 0 then
		vim.notify("psmux send-keys failed", vim.log.levels.ERROR)
	end
end

local function leave_visual()
	local esc = vim.api.nvim_replace_termcodes("<Esc>", true, false, true)
	vim.api.nvim_feedkeys(esc, "x", false)
end

function M.send_visual_lines()
	if not in_psmux() then
		vim.cmd("ToggleTermSendVisualLines")
		return
	end

	local start_line = math.min(vim.fn.line("v"), vim.fn.line("."))
	local end_line = math.max(vim.fn.line("v"), vim.fn.line("."))
	local lines = vim.api.nvim_buf_get_lines(0, start_line - 1, end_line, false)
	leave_visual()

	if #lines == 0 then
		return
	end

	resolve_target(function(pane_id)
		send_text(pane_id, table.concat(lines, "\n"))
	end)
end

function M.pick_target()
	if not in_psmux() then
		vim.notify("Not running inside psmux", vim.log.levels.WARN)
		return
	end

	local panes = list_other_panes()
	if #panes == 0 then
		vim.notify("No other psmux panes", vim.log.levels.INFO)
		return
	end

	select_pane(panes, function(pane_id)
		vim.notify("psmux target: " .. pane_id, vim.log.levels.INFO)
	end)
end

return M
