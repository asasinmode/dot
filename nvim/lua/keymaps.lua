local function map(mode, lhs, rhs, opts)
	opts = opts or {}
	if opts.silent == nil then
		opts.silent = true
	end
	vim.keymap.set(mode, lhs, rhs, opts)
end

local function project_root()
	return vim.fs.root(0, { ".git" }) or vim.uv.cwd()
end

-- Inline symbol kind filter for <leader>ss (fixes the old broken require("config") call)
local symbol_filter = {
	default = {
		"Class",
		"Constructor",
		"Enum",
		"Field",
		"Function",
		"Interface",
		"Method",
		"Module",
		"Namespace",
		"Package",
		"Property",
		"Struct",
		"Trait",
	},
	markdown = true,
	help = true,
	lua = {
		"Class",
		"Constructor",
		"Enum",
		"Field",
		"Function",
		"Interface",
		"Method",
		"Module",
		"Namespace",
		-- Omit "Package" because lua_ls emits it for control-flow blocks
		"Property",
		"Struct",
		"Trait",
	},
}

-- Keep cursor centered while half-page scrolling
map("n", "<C-d>", "<C-d>zz")
map("n", "<C-u>", "<C-u>zz")

-- Delete to the black-hole register without clobbering the clipboard
map({ "n", "v" }, "<leader>d", '"_d', { desc = "Delete without yanking" })

-- Move visually across wrapped lines when no count is given
map("n", "j", "v:count == 0 ? 'gj' : 'j'", { expr = true })
map("n", "k", "v:count == 0 ? 'gk' : 'k'", { expr = true })

-- Window navigation and resizing
map("n", "<C-h>", "<C-w>h", { desc = "Go to left window" })
map("n", "<C-j>", "<C-w>j", { desc = "Go to lower window" })
map("n", "<C-k>", "<C-w>k", { desc = "Go to upper window" })
map("n", "<C-l>", "<C-w>l", { desc = "Go to right window" })
map("n", "<C-Up>", "<cmd>resize +2<cr>", { desc = "Increase window height" })
map("n", "<C-Down>", "<cmd>resize -2<cr>", { desc = "Decrease window height" })
map("n", "<C-Left>", "<cmd>vertical resize -2<cr>", { desc = "Decrease window width" })
map("n", "<C-Right>", "<cmd>vertical resize +2<cr>", { desc = "Increase window width" })

-- Move lines up and down
map("n", "<A-j>", "<cmd>m .+1<cr>==", { desc = "Move line down" })
map("n", "<A-k>", "<cmd>m .-2<cr>==", { desc = "Move line up" })
map("i", "<A-j>", "<esc><cmd>m .+1<cr>==gi", { desc = "Move line down" })
map("i", "<A-k>", "<esc><cmd>m .-2<cr>==gi", { desc = "Move line up" })
map("v", "<A-j>", ":m '>+1<cr>gv=gv", { desc = "Move selection down" })
map("v", "<A-k>", ":m '<-2<cr>gv=gv", { desc = "Move selection up" })

-- Buffer navigation and closing without collapsing splits
map("n", "<S-h>", "<cmd>bprevious<cr>", { desc = "Prev buffer" })
map("n", "<S-l>", "<cmd>bnext<cr>", { desc = "Next buffer" })
map("n", "<leader>db", "<cmd>bp|bd#<cr>", { desc = "Delete current buffer" })

-- Clear search highlight on <esc>
map({ "i", "n" }, "<esc>", "<cmd>noh<cr><esc>", { desc = "Escape and clear hlsearch" })

-- Make n always search forward and N always search backward
map({ "n", "x", "o" }, "n", "'Nn'[v:searchforward]", { expr = true, desc = "Next search result" })
map({ "n", "x", "o" }, "N", "'nN'[v:searchforward]", { expr = true, desc = "Prev search result" })

-- Insert-mode undo breakpoints at common punctuation
map("i", ",", ",<c-g>u")
map("i", ".", ".<c-g>u")
map("i", ";", ";<c-g>u")

-- Keep visual selection active after shifting indentation
map("v", "<", "<gv")
map("v", ">", ">gv")

-- Native LSP completion trigger and enter-to-accept (only when an item is selected)
map("i", "<C-Space>", function()
	vim.lsp.completion.get()
end, { desc = "Trigger LSP completion" })

map("i", "<CR>", function()
	if vim.fn.pumvisible() == 1 and vim.fn.complete_info({ "selected" }).selected ~= -1 then
		return vim.api.nvim_replace_termcodes("<C-y>", true, true, true)
	end
	if _G.MiniPairs then
		return _G.MiniPairs.cr()
	end
	return vim.api.nvim_replace_termcodes("<CR>", true, true, true)
end, { expr = true, replace_keycodes = false, desc = "Accept selected completion or MiniPairs newline" })

-- Manual formatting (also runs SQL formatting, which is skipped on save)
map({ "n", "v" }, "<leader>cf", function()
	require("conform").format({ async = true, timeout_ms = 5000, lsp_format = "fallback" })
end, { desc = "Format buffer or selection" })

-- Diagnostics navigation via Neovim's non-deprecated vim.diagnostic.jump()
local function diag_jump(count, severity)
	return function()
		vim.diagnostic.jump({
			count = count,
			severity = severity and vim.diagnostic.severity[severity] or nil,
		})
	end
end

map("n", "<leader>df", vim.diagnostic.open_float, { desc = "Floating line diagnostics" })
map("n", "]d", diag_jump(1), { desc = "Next diagnostic" })
map("n", "[d", diag_jump(-1), { desc = "Prev diagnostic" })
map("n", "]e", diag_jump(1, "ERROR"), { desc = "Next error" })
map("n", "[e", diag_jump(-1, "ERROR"), { desc = "Prev error" })
map("n", "]w", diag_jump(1, "WARN"), { desc = "Next warning" })
map("n", "[w", diag_jump(-1, "WARN"), { desc = "Prev warning" })

-- Option toggles
map("n", "<leader>taf", function()
	local enabled = vim.g.autoformat == nil or vim.g.autoformat
	vim.g.autoformat = not enabled
	vim.b.autoformat = nil
	vim.notify("Autoformat " .. (vim.g.autoformat and "enabled" or "disabled"))
end, { desc = "Toggle auto formatting" })

map("n", "<leader>ts", function()
	vim.opt_local.spell = not vim.opt_local.spell:get()
	vim.notify("Spell " .. (vim.opt_local.spell:get() and "enabled" or "disabled"))
end, { desc = "Toggle spelling" })

map("n", "<leader>tw", function()
	vim.opt_local.wrap = not vim.opt_local.wrap:get()
	vim.notify("Wrap " .. (vim.opt_local.wrap:get() and "enabled" or "disabled"))
end, { desc = "Toggle word wrap" })

map("n", "<leader>td", function()
	local next_state = not vim.diagnostic.is_enabled()
	vim.diagnostic.enable(next_state)
	vim.notify("Diagnostics " .. (next_state and "enabled" or "disabled"))
end, { desc = "Toggle diagnostics" })

map("n", "<leader>tc", function()
	local next_val = vim.opt_local.conceallevel:get() == 0 and 3 or 0
	vim.opt_local.conceallevel = next_val
	vim.notify("Conceallevel set to " .. next_val)
end, { desc = "Toggle conceal" })

-- Keep built-in gc/gcc commenting intact and alias mc/mcc to it (remap = true required)
map({ "n", "x", "o" }, "mc", "gc", { remap = true, desc = "Toggle comment (alias for gc)" })
map("n", "mcc", "gcc", { remap = true, desc = "Toggle comment line (alias for gcc)" })

-- File explorer and pickers (snacks.nvim)
map("n", "<leader>pv", function()
	Snacks.explorer({ cwd = project_root() })
end, { desc = "Toggle file explorer" })

map("n", "<leader>sr", function()
	Snacks.picker.recent({ filter = { cwd = true } })
end, { desc = "Search recent files (cwd)" })

map("n", "<leader>sg", function()
	Snacks.picker.grep({ cwd = project_root() })
end, { desc = "Grep root dir" })

map("n", "<leader>sf", function()
	Snacks.picker.files({ cwd = project_root() })
end, { desc = "Search files (root)" })

map("n", "<leader>sk", function()
	Snacks.picker.keymaps()
end, { desc = "Search keymaps" })

map("n", "<leader>sh", function()
	Snacks.picker.help()
end, { desc = "Search help" })

map("n", "<leader>sd", function()
	Snacks.picker.diagnostics()
end, { desc = "Search diagnostics" })

map("n", "<leader>sb", function()
	Snacks.picker.lines()
end, { desc = "Search buffer lines" })

map("n", "<leader>sc", function()
	Snacks.picker.git_log()
end, { desc = "Search git commits" })

map("n", "<leader>ss", function()
	Snacks.picker.lsp_symbols({ filter = symbol_filter })
end, { desc = "Search document symbols" })

-- Jump between LSP references (re-applied on FileType so built-in ftplugins don't overwrite [[ / ]])
local function map_word_jumps(buf)
	map("n", "]]", function()
		Snacks.words.jump(vim.v.count1, true)
	end, { buffer = buf, desc = "Next reference" })
	map("n", "[[", function()
		Snacks.words.jump(-vim.v.count1, true)
	end, { buffer = buf, desc = "Prev reference" })
end

map_word_jumps(nil)
vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("config_word_jumps", { clear = true }),
	callback = function(ev)
		map_word_jumps(ev.buf)
	end,
})

-- Git
map("n", "<leader>gs", "<cmd>Git<cr>", { desc = "Git status (fugitive)" })

-- Leap motion and enhanced 1-char f/F/t/T (lazy-cached because plugins.lua loads after keymaps.lua)
map({ "n", "x", "o" }, "s", "<Plug>(leap)", { silent = false, desc = "Leap" })

local clever_f, clever_t
local function leap_ft(key_args)
	local leap = require("leap")
	local user = require("leap.user")
	if not clever_f then
		clever_f = user.with_traversal_keys("f", "F")
		clever_t = user.with_traversal_keys("t", "T")
	end
	local opts = key_args.kind == "f" and clever_f or clever_t
	leap.leap({
		inputlen = 1,
		inclusive = true,
		backward = key_args.backward,
		offset = key_args.offset,
		opts = vim.tbl_deep_extend("keep", {
			labels = "",
			safe_labels = vim.fn.mode(1):match("o") and "" or nil,
		}, opts),
	})
end

map({ "n", "x", "o" }, "f", function()
	leap_ft({ kind = "f" })
end, { desc = "Leap forward to char" })
map({ "n", "x", "o" }, "F", function()
	leap_ft({ kind = "f", backward = true })
end, { desc = "Leap backward to char" })
map({ "n", "x", "o" }, "t", function()
	leap_ft({ kind = "t", offset = -1 })
end, { desc = "Leap forward till char" })
map({ "n", "x", "o" }, "T", function()
	leap_ft({ kind = "t", backward = true, offset = 1 })
end, { desc = "Leap backward till char" })

-- Note: Q is intentionally left unmapped for Neovim 0.13 native multicursor
