local M = {}

M.config = {
	show_layout_info = true,
	pane_size = 17,
}

local target_pane = nil

local function in_psmux()
	return vim.env.TMUX ~= nil and vim.env.TMUX ~= "" and vim.fn.executable("psmux") == 1
end

local function run(...)
	local out = vim.fn.system({ "psmux", ... })
	return out, vim.v.shell_error
end

local function project_dir()
	return vim.fs.root(0, ".git") or vim.fn.getcwd()
end

local function is_current_pane(id, active)
	if vim.env.TMUX_PANE and vim.env.TMUX_PANE ~= "" then
		return id == vim.env.TMUX_PANE
	end
	return active == "1"
end

local function tonumber_or_nil(value)
	return tonumber(value)
end

-- Optional picker labels. Disable with M.config.show_layout_info = false.
-- To remove: delete this block, the extra list-panes fields, and call format_pane_plain.
local function pane_position(pane)
	local left, top = pane.left, pane.top
	local width, height = pane.width, pane.height
	local win_w, win_h = pane.window_width, pane.window_height
	if not (left and top and width and height and win_w and win_h) then
		return nil
	end
	if win_w <= 0 or win_h <= 0 or width <= 0 or height <= 0 then
		return nil
	end

	local cx = left + width / 2
	local cy = top + height / 2
	local horiz, vert
	if width / win_w < 0.66 then
		horiz = cx < win_w / 2 and "left" or "right"
	end
	if height / win_h < 0.66 then
		vert = cy < win_h / 2 and "top" or "bottom"
	end

	if vert and horiz then
		return vert .. "-" .. horiz
	end
	return vert or horiz
end

local function pane_folder(path)
	if not path or path == "" then
		return nil
	end
	path = path:gsub("[/\\]+$", "")
	if path == "" then
		return nil
	end
	return path:match("([^/\\]+)$")
end

local function format_pane_plain(pane)
	return string.format("Pane %s - %s", pane.index, pane.command)
end

local function format_pane_item(pane)
	if not M.config.show_layout_info then
		return format_pane_plain(pane)
	end

	local pos = pane_position(pane)
	local folder = pane_folder(pane.path)
	local label = pos and string.format("Pane %s (%s) - %s", pane.index, pos, pane.command)
		or format_pane_plain(pane)
	if folder then
		label = label .. " [" .. folder .. "]"
	end
	return label
end

local function list_other_panes()
	local out, err = run(
		"list-panes",
		"-F",
		"#{pane_id}\t#{pane_index}\t#{pane_active}\t#{pane_current_command}\t#{pane_left}\t#{pane_top}\t#{pane_width}\t#{pane_height}\t#{window_width}\t#{window_height}\t#{pane_current_path}"
	)
	if err ~= 0 then
		return {}
	end

	local panes = {}
	for line in out:gmatch("[^\r\n]+") do
		local fields = {}
		for field in (line .. "\t"):gmatch("(.-)\t") do
			fields[#fields + 1] = field
		end
		local id, index, active, command = fields[1], fields[2], fields[3], fields[4]
		if id and not is_current_pane(id, active) then
			panes[#panes + 1] = {
				id = id,
				index = index,
				command = command or "",
				left = tonumber_or_nil(fields[5]),
				top = tonumber_or_nil(fields[6]),
				width = tonumber_or_nil(fields[7]),
				height = tonumber_or_nil(fields[8]),
				window_width = tonumber_or_nil(fields[9]),
				window_height = tonumber_or_nil(fields[10]),
				path = fields[11],
			}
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

local function flash_pane_numbers()
	pcall(vim.system, { "psmux", "display-panes" })
end

local function select_pane(panes, cb)
	flash_pane_numbers()
	vim.ui.select(panes, {
		prompt = "Target psmux pane:",
		format_item = format_pane_item,
	}, function(choice)
		if choice then
			target_pane = choice.id
			cb(choice.id)
		end
	end)
end

local function split_pane(detach)
	local before = {}
	for _, pane in ipairs(list_other_panes()) do
		before[pane.id] = true
	end

	local args = { "split-window", "-v" }
	if detach then
		args[#args + 1] = "-d"
	end
	if M.config.pane_size ~= nil then
		args[#args + 1] = "-l"
		args[#args + 1] = tostring(M.config.pane_size)
	end
	vim.list_extend(args, { "-c", project_dir(), "-P", "-F", "#{pane_id}" })

	local out, err = run(unpack(args))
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
		local id = split_pane(true)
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

function M.new_pane()
	if not in_psmux() then
		vim.notify("Not running inside psmux", vim.log.levels.WARN)
		return
	end

	local id = split_pane(false)
	if not id then
		vim.notify("Failed to create psmux pane", vim.log.levels.ERROR)
		return
	end
	target_pane = id
end

return M
