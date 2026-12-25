local function gh(repo)
	return "https://github.com/" .. repo
end

-- Must be registered before vim.pack.add() so initial installs also run :TSUpdate
vim.api.nvim_create_autocmd("PackChanged", {
	group = vim.api.nvim_create_augroup("config_pack_hooks", { clear = true }),
	callback = function(ev)
		local name = ev.data.spec and ev.data.spec.name
		local kind = ev.data.kind
		if name == "nvim-treesitter" and (kind == "install" or kind == "update") then
			if not ev.data.active then
				vim.cmd.packadd("nvim-treesitter")
			end
			if vim.fn.executable("tree-sitter") == 1 then
				pcall(vim.cmd, "TSUpdate")
			end
		end
	end,
})

-- Native Neovim 0.12/0.13 plugin management (lockfile stored at nvim-pack-lock.json)
vim.pack.add({
	gh("navarasu/onedark.nvim"),
	gh("nvim-tree/nvim-web-devicons"),
	gh("folke/snacks.nvim"), -- explorer, picker, input, LSP word highlights
	gh("rachartier/tiny-cmdline.nvim"), -- centered floating cmdline over native ui2
	{ src = gh("nvim-treesitter/nvim-treesitter"), version = "main" },
	{ src = gh("nvim-treesitter/nvim-treesitter-textobjects"), version = "main" },
	gh("nvim-mini/mini.pairs"),
	gh("nvim-mini/mini.surround"),
	gh("nvim-mini/mini.ai"),
	gh("JoosepAlviste/nvim-ts-context-commentstring"), -- JSX/Vue/HTML commentstring for built-in gc/gcc
	"https://codeberg.org/andyg/leap.nvim",
	gh("neovim/nvim-lspconfig"),
	gh("mason-org/mason.nvim"),
	gh("b0o/SchemaStore.nvim"), -- JSON and YAML schemas for jsonls/yamlls
	gh("folke/lazydev.nvim"), -- Neovim and vim.uv type definitions for lua_ls
	gh("stevearc/conform.nvim"),
	gh("tpope/vim-fugitive"),
	gh("tpope/vim-sleuth"), -- auto-detect tabstop/shiftwidth/expandtab per file
	gh("tpope/vim-repeat"),
}, { confirm = false })

-- 1. Colorscheme: onedark "deep" with transparent main and floating surfaces
require("onedark").setup({
	style = "deep",
	transparent = true,
	highlights = {
		NormalFloat = { fg = "$fg", bg = "none" },
		FloatBorder = { fg = "$grey", bg = "none" },
		FloatTitle = { fg = "$cyan", bg = "none" },
		Pmenu = { fg = "$fg", bg = "none" },
		PmenuBorder = { fg = "$grey", bg = "none" },
		PmenuSbar = { bg = "none" },
		PmenuSel = { fg = "$fg", bg = "$bg2" },
		PmenuThumb = { bg = "$grey" },
		PmenuKind = { fg = "$cyan", bg = "none" },
		PmenuExtra = { fg = "$light_grey", bg = "none" },
		MsgArea = { fg = "$fg", bg = "none" },
		TinyCmdlineNormal = { fg = "$fg", bg = "none" },
		TinyCmdlineBorder = { fg = "$grey", bg = "none" },
		TinyCmdlineTitle = { fg = "$cyan", bg = "none" },
		StatusLine = { fg = "$fg", bg = "none" },
		StatusLineNC = { fg = "$grey", bg = "none" },
		SnacksPicker = { fg = "$fg", bg = "none" },
		SnacksPickerNormal = { fg = "$fg", bg = "none" },
		SnacksPickerBorder = { fg = "$grey", bg = "none" },
		SnacksPickerTitle = { fg = "$cyan", bg = "none" },
		SnacksPickerBox = { fg = "$fg", bg = "none" },
		SnacksPickerBoxBorder = { fg = "$grey", bg = "none" },
		SnacksPickerBoxTitle = { fg = "$cyan", bg = "none" },
		SnacksPickerInput = { fg = "$fg", bg = "none" },
		SnacksPickerInputBorder = { fg = "$grey", bg = "none" },
		SnacksPickerInputTitle = { fg = "$cyan", bg = "none" },
		SnacksPickerList = { fg = "$fg", bg = "none" },
		SnacksPickerListBorder = { fg = "$grey", bg = "none" },
		SnacksPickerListTitle = { fg = "$cyan", bg = "none" },
		SnacksPickerPreview = { fg = "$fg", bg = "none" },
		SnacksPickerPreviewBorder = { fg = "$grey", bg = "none" },
		SnacksPickerPreviewTitle = { fg = "$cyan", bg = "none" },
		SnacksInputNormal = { fg = "$fg", bg = "none" },
		SnacksInputBorder = { fg = "$grey", bg = "none" },
		SnacksInputTitle = { fg = "$cyan", bg = "none" },
	},
})
require("onedark").load()

-- 2. Native ui2 message/cmdline layer + centered top floating cmdline
-- Route confirm prompts to "cmd" to avoid Neovim 0.13 issue #42154 with cmdheight=0
require("vim._core.ui2").enable({
	msg = {
		targets = { default = "msg", confirm = "cmd" },
	},
})
require("tiny-cmdline").setup({
	position = { x = "50%", y = "15%" }, -- top-centered float; inherits vim.o.winborder = "rounded"
	native_types = { "/", "?" }, -- keep incremental search at the bottom
})

-- 3. Icons
require("nvim-web-devicons").setup({})

-- 4. snacks.nvim: explorer rename/move calls Snacks.rename.rename_file() automatically for LSP imports,
-- and picker replaces vim.ui.select by default
require("snacks").setup({
	explorer = {
		enabled = true,
		replace_netrw = true,
	},
	picker = {
		enabled = true,
		sources = {
			recent = {
				filter = {
					-- Exclude directories (e.g. the unlisted dir buffer left when starting `nvim .`)
					filter = function(item)
						local stat = item.file and vim.uv.fs_stat(item.file)
						return stat ~= nil and stat.type ~= "directory"
					end,
				},
			},
			explorer = {
				-- Explicit sidebar layout: setting layout.layout skips preset merging in snacks.nvim,
				-- so repeat sidebar sizing/options here to move the search bar to the bottom and auto-hide it
				layout = {
					preview = "main",
					hidden = { "input", "preview" },
					auto_hide = { "input" },
					layout = {
						backdrop = false,
						width = 31,
						min_width = 31,
						height = 0,
						position = "left",
						border = "none",
						box = "vertical",
						{ win = "list", border = "none" },
						{
							win = "input",
							height = 1,
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
						},
						{ win = "preview", title = "{preview}", height = 0.4, border = "top" },
					},
				},
				win = {
					list = {
						keys = {
							-- Keep the sidebar open on <Esc>/q; toggle it only with <leader>pv
							["<Esc>"] = false,
							["q"] = false,
						},
					},
					input = {
						keys = {
							-- Return focus to the tree (which auto-hides the input) instead of closing the sidebar
							["<Esc>"] = "focus_list",
							["q"] = "focus_list",
							["<C-c>"] = { "focus_list", mode = "i" },
						},
					},
				},
			},
		},
	},
	input = { enabled = true },
	words = { enabled = true },
})

-- 5. Treesitter (main branch rewrite: parser/query manager only; features are enabled via FileType)
-- On Windows, main branch calls `tree-sitter build`, which respects CC rather than the removed .compilers field
if vim.fn.has("win32") == 1 and not vim.env.CC and vim.fn.executable("gcc") == 1 then
	vim.env.CC = "gcc"
end

local ts = require("nvim-treesitter")
ts.setup({
	install_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "site"),
})

local wanted_parsers = {
	"css",
	"diff",
	"html",
	"javascript",
	"json",
	"json5",
	"lua",
	"luap",
	"markdown",
	"markdown_inline",
	"query",
	"regex",
	"sql",
	"typescript",
	"vim",
	"vimdoc",
	"vue",
	"yaml",
}

if vim.fn.executable("tree-sitter") == 1 then
	local installed = {}
	for _, lang in ipairs(ts.get_installed("parsers")) do
		installed[lang] = true
	end
	local missing = vim.tbl_filter(function(lang)
		return not installed[lang]
	end, wanted_parsers)
	if #missing > 0 then
		ts.install(missing)
	end
end

vim.api.nvim_create_autocmd("FileType", {
	group = vim.api.nvim_create_augroup("config_treesitter", { clear = true }),
	callback = function(ev)
		if pcall(vim.treesitter.start, ev.buf) then
			vim.bo[ev.buf].indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
		end
	end,
})

-- 6. Editing helpers (mini.pairs, mini.surround, mini.ai)
require("mini.pairs").setup({})

require("mini.surround").setup({
	mappings = {
		add = "msa",
		delete = "msd",
		find = "msf",
		find_left = "msF",
		highlight = "msh",
		replace = "msr",
		update_n_lines = "",
	},
})

local ai = require("mini.ai")
ai.setup({
	n_lines = 500,
	-- Uses textobjects.scm queries supplied by nvim-treesitter-textobjects (main branch)
	custom_textobjects = {
		o = ai.gen_spec.treesitter({
			a = { "@block.outer", "@conditional.outer", "@loop.outer" },
			i = { "@block.inner", "@conditional.inner", "@loop.inner" },
		}, {}),
		f = ai.gen_spec.treesitter({ a = "@function.outer", i = "@function.inner" }, {}),
		c = ai.gen_spec.treesitter({ a = "@class.outer", i = "@class.inner" }, {}),
	},
})

-- 7. Context-aware commentstring for built-in gc/gcc (and mc/mcc aliases)
require("ts_context_commentstring").setup({ enable_autocmd = false })
local orig_get_option = vim.filetype.get_option
---@diagnostic disable-next-line: duplicate-set-field
vim.filetype.get_option = function(filetype, option)
	return option == "commentstring"
			and require("ts_context_commentstring.internal").calculate_commentstring()
		or orig_get_option(filetype, option)
end

-- 8. Lua/Neovim API type info for lua_ls
require("lazydev").setup({
	library = {
		{ path = "${3rd}/luv/library", words = { "vim%.uv" } },
	},
})

-- 9. Formatting (conform.nvim)
local sql_fts = { sql = true, mysql = true, plsql = true }

require("conform").setup({
	default_format_opts = {
		timeout_ms = 5000,
		lsp_format = "fallback",
	},
	format_on_save = function(bufnr)
		local ft = vim.bo[bufnr].filetype
		if vim.g.autoformat == false or vim.b[bufnr].autoformat == false or sql_fts[ft] then
			return
		end
		return { timeout_ms = 5000, lsp_format = "fallback" }
	end,
	formatters_by_ft = {
		lua = { "stylua" },
		rust = { "rustfmt" },
		sql = { "sqlfluff" },
		mysql = { "sqlfluff" },
		plsql = { "sqlfluff" },
		javascript = { "oxfmt" },
		javascriptreact = { "oxfmt" },
		typescript = { "oxfmt" },
		typescriptreact = { "oxfmt" },
		vue = { "oxfmt" },
		svelte = { "oxfmt" },
		astro = { "oxfmt" },
		html = { "oxfmt" },
		css = { "oxfmt" },
		markdown = { "oxfmt" },
		json = { "oxfmt" },
		yaml = { "oxfmt" },
	},
	formatters = {
		-- SQL runs only via <leader>cf; reading from stdin means backticks (`) fail for column names on Windows
		sqlfluff = {
			args = { "format", "--dialect", "ansi", "-" },
			require_cwd = false,
		},
	},
})
