-- Minimal global statusline matching onedark.nvim "deep" palette with transparent center
local M = {}

local mode_map = {
	n = { "NORMAL", "Normal" },
	no = { "O-PEND", "Normal" },
	nov = { "O-PEND", "Normal" },
	noV = { "O-PEND", "Normal" },
	["no\22"] = { "O-PEND", "Normal" },
	niI = { "NORMAL", "Normal" },
	niR = { "NORMAL", "Normal" },
	niV = { "NORMAL", "Normal" },
	nt = { "NORMAL", "Normal" },
	i = { "INSERT", "Insert" },
	ic = { "INSERT", "Insert" },
	ix = { "INSERT", "Insert" },
	v = { "VISUAL", "Visual" },
	vs = { "VISUAL", "Visual" },
	V = { "V-LINE", "Visual" },
	Vs = { "V-LINE", "Visual" },
	["\22"] = { "V-BLOCK", "Visual" },
	["\22s"] = { "V-BLOCK", "Visual" },
	s = { "SELECT", "Visual" },
	S = { "S-LINE", "Visual" },
	["\19"] = { "S-BLOCK", "Visual" },
	R = { "REPLACE", "Replace" },
	Rc = { "REPLACE", "Replace" },
	Rx = { "REPLACE", "Replace" },
	Rv = { "V-REPLACE", "Replace" },
	c = { "COMMAND", "Command" },
	cv = { "EX", "Command" },
	ce = { "EX", "Command" },
	r = { "PROMPT", "Command" },
	rm = { "MORE", "Command" },
	["r?"] = { "CONFIRM", "Command" },
	["!"] = { "SHELL", "Command" },
	t = { "TERMINAL", "Terminal" },
}

local special_fts = {
	help = true,
	snacks_picker_list = true,
	snacks_picker_input = true,
	snacks_explorer = true,
	fugitive = true,
	mason = true,
	gitcommit = true,
	checkhealth = true,
}

local mode_colors = {
	Normal = "#8bcd5b",
	Insert = "#41a7fc",
	Visual = "#c75ae8",
	Replace = "#f65866",
	Command = "#efbd5d",
	Terminal = "#34bfd0",
}

local function setup_highlights()
	local set = vim.api.nvim_set_hl
	local bg0 = "#1a212e"
	local bg3 = "#2a324a"

	set(0, "StatusLine", { fg = "#93a4c3", bg = "none" })
	set(0, "StatusLineNC", { fg = "#455574", bg = "none" })

	-- Generate main, outer-cap (transparent bg), and inner-transition (pill bg) highlights per mode
	for name, color in pairs(mode_colors) do
		set(0, "StlMode" .. name, { fg = bg0, bg = color, bold = true })
		set(0, "StlMode" .. name .. "Edge", { fg = color, bg = "none" })
		set(0, "StlMode" .. name .. "Sep", { fg = color, bg = bg3 })
	end

	set(0, "StlPill", { fg = "#93a4c3", bg = bg3 })
	set(0, "StlPillSep", { fg = "#6c7d9c", bg = bg3 })
	set(0, "StlPillEdge", { fg = bg3, bg = "none" })
	set(0, "StlDim", { fg = "#6c7d9c", bg = "none" })
	set(0, "StlMacro", { fg = "#f65866", bg = "none", bold = true })
end

setup_highlights()

-- Pure-Lua .git/HEAD reader (avoids spawning git subprocesses, keeping Windows fast)
local branch_cache = {}

local function read_first_line(path)
	local f = io.open(path, "r")
	if not f then
		return nil
	end
	local line = f:read("*l")
	f:close()
	return line
end

local function is_abs_path(path)
	return path:sub(1, 1) == "/" or path:match("^%a:[/\\]") ~= nil
end

local function detect_branch(buf)
	local name = vim.api.nvim_buf_get_name(buf)
	local start_dir = (name ~= "" and vim.fs.dirname(name)) or vim.uv.cwd()
	if not start_dir or start_dir == "" then
		return ""
	end

	local git_path = vim.fs.find(".git", { path = start_dir, upward = true })[1]
	if not git_path then
		return ""
	end

	local stat = vim.uv.fs_stat(git_path)
	if not stat then
		return ""
	end

	local git_dir = git_path
	-- Worktrees and submodules store a ".git" file containing "gitdir: <path>"
	if stat.type == "file" then
		local line = read_first_line(git_path)
		local target = line and line:match("^gitdir:%s*(.+)$")
		if not target then
			return ""
		end
		if not is_abs_path(target) then
			target = vim.fs.normalize(vim.fs.joinpath(vim.fs.dirname(git_path), target))
		end
		git_dir = target
	end

	local head = read_first_line(vim.fs.joinpath(git_dir, "HEAD"))
	if not head then
		return ""
	end
	return head:match("^ref: refs/heads/(.+)$") or head:sub(1, 7)
end

local function refresh_branch(buf)
	buf = (buf and buf > 0) and buf or vim.api.nvim_get_current_buf()
	if vim.api.nvim_buf_is_valid(buf) then
		branch_cache[buf] = detect_branch(buf)
	end
end

local function escape(str)
	return (str:gsub("%%", "%%%%"))
end

function M.render()
	local buf = vim.api.nvim_get_current_buf()
	local ft = vim.bo[buf].filetype

	-- Keep special/utility buffers uncluttered
	if special_fts[ft] then
		local label = ft ~= "" and ft or "[No Name]"
		return table.concat({
			"%#StlDim# ",
			escape(label),
			" %=",
			"%l:%c ",
		})
	end

	local mode = vim.api.nvim_get_mode().mode
	local mode_info = mode_map[mode] or { mode:upper(), "Normal" }
	local hl = "StlMode" .. mode_info[2]
	local hl_edge = hl .. "Edge"
	local hl_sep = hl .. "Sep"

	local bufname = vim.api.nvim_buf_get_name(buf)
	local filename = bufname ~= "" and vim.fn.fnamemodify(bufname, ":t") or "[No Name]"
	local flags = ""
	if vim.bo[buf].modified then
		flags = " [+]"
	elseif vim.bo[buf].readonly or not vim.bo[buf].modifiable then
		flags = " [RO]"
	end

	local branch = branch_cache[buf]
	if branch == nil then
		branch = detect_branch(buf)
		branch_cache[buf] = branch
	end

	-- Seamless left bubble: mode pill flowing directly into filename | branch pill
	local left = {
		string.format("%%#%s#%%#%s#%s %%#%s#", hl_edge, hl, mode_info[1], hl_sep),
		string.format("%%#StlPill# %s%s", escape(filename), flags),
	}

	if branch ~= "" then
		left[#left + 1] = string.format(" %%#StlPillSep#|%%#StlPill#  %s", escape(branch))
	end

	left[#left + 1] = "%#StlPillEdge#%#StatusLine#"

	local diag = vim.diagnostic.status()
	if diag ~= "" then
		left[#left + 1] = " " .. diag .. "%#StatusLine#"
	end

	-- Transparent hints before the right bubble
	local hints = {}

	local reg = vim.fn.reg_recording()
	if reg ~= "" then
		hints[#hints + 1] = string.format("%%#StlMacro#recording @%s%%#StatusLine#", escape(reg))
	end

	local progress = vim.ui.progress_status()
	if progress ~= "" then
		hints[#hints + 1] = string.format("%%#StlDim#%s%%#StatusLine#", escape(progress))
	end

	local right = {}
	if #hints > 0 then
		right[#right + 1] = table.concat(hints, " ") .. " "
	end

	-- Pending keys when showcmdloc = "statusline" (renders empty when idle)
	right[#right + 1] = "%#StlDim#%S%#StatusLine#"

	-- Seamless right bubble: optional filetype pill flowing directly into location pill
	if ft ~= "" then
		right[#right + 1] = string.format("%%#StlPillEdge#%%#StlPill#%s %%#%s#", escape(ft), hl_sep)
	else
		right[#right + 1] = string.format("%%#%s#", hl_edge)
	end

	right[#right + 1] = string.format("%%#%s# %%l:%%c%%#%s#%%#StatusLine#", hl, hl_edge)

	return table.concat(left, "") .. "%=" .. table.concat(right, "")
end

local group = vim.api.nvim_create_augroup("config_statusline", { clear = true })

vim.api.nvim_create_autocmd("ColorScheme", {
	group = group,
	callback = setup_highlights,
})

vim.api.nvim_create_autocmd({ "BufEnter", "FocusGained", "DirChanged", "ShellCmdPost" }, {
	group = group,
	callback = function(ev)
		refresh_branch(ev.buf)
	end,
})

vim.api.nvim_create_autocmd("BufDelete", {
	group = group,
	callback = function(ev)
		branch_cache[ev.buf] = nil
	end,
})

-- Redraw statusline smoothly when LSP/native progress or macro recording changes
vim.api.nvim_create_autocmd({ "Progress", "RecordingEnter", "RecordingLeave" }, {
	group = group,
	callback = function()
		vim.schedule(function()
			pcall(vim.api.nvim__redraw, { statusline = true })
		end)
	end,
})

vim.o.statusline = "%!v:lua.require'statusline'.render()"

return M
