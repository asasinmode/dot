-- Leaders must be set before any keymaps or plugins load
vim.g.mapleader = " "
vim.g.maplocalleader = "\\"

-- Disable unused Python 3 provider and Vim's opinionated markdown indent/wrap overrides
vim.g.loaded_python3_provider = 0
vim.g.markdown_recommended_style = 0

-- Fix localized error/UI messages on Windows (guarded so macOS/Linux don't error if locale differs)
if vim.fn.has("win32") == 1 then
	pcall(vim.api.nvim_exec2, "language en_US", {})
end

local opt = vim.opt

opt.encoding = "utf-8"
opt.fileencoding = "utf-8"
opt.fileencodings = { "ucs-bom", "utf-8", "default", "latin1" }

-- Editing and indentation (tabs by default; vim-sleuth overrides per file)
opt.expandtab = false
opt.tabstop = 2
opt.shiftwidth = 2
opt.shiftround = true
opt.smartindent = true
opt.formatoptions = "jcroqlnt"
opt.undofile = true
opt.undolevels = 10000
opt.clipboard = "unnamedplus"

-- Search
opt.hlsearch = false
opt.ignorecase = true
opt.smartcase = true
opt.inccommand = "nosplit"
opt.grepprg = "rg --vimgrep"
opt.grepformat = "%f:%l:%c:%m"

-- UI and navigation
opt.number = true
opt.relativenumber = true
opt.cursorline = false
opt.signcolumn = "no"
opt.conceallevel = 3
opt.scrolloff = 8
opt.sidescrolloff = 8
opt.splitbelow = true
opt.splitright = true
opt.winminwidth = 5
opt.termguicolors = true
opt.showmode = false
opt.wildmode = "longest:full,full"
opt.shortmess:append({ W = true, I = true, c = true })

-- Timing, sessions, spelling, and project-local config (with trust prompt)
opt.timeoutlen = 300
opt.updatetime = 200
opt.sessionoptions = { "buffers", "curdir", "tabpages", "winsize" }
opt.spelllang = { "en" }
opt.exrc = true
opt.secure = true

-- Must be set before vim._core.ui2.enable() and tiny-cmdline.nvim initialize
opt.cmdheight = 0

-- Use conform.nvim for gq formatting when invoked
vim.o.formatexpr = "v:lua.require'conform'.formatexpr()"

-- Neovim 0.12/0.13 native UI and completion
vim.o.winborder = "rounded"
vim.o.pumborder = "rounded" -- rounded borders on the native completion popup menu
vim.o.laststatus = 3 -- single global statusline across splits
vim.o.showcmdloc = "statusline" -- keep pending key counts visible via %S when cmdheight = 0
vim.o.autoread = true -- uses native 0.13 libuv file watchers to reload external changes

-- Native autocompletion; LSP omnifunc ("o") is prepended buffer-locally on LspAttach
-- First menu item is auto-selected without inserting text via CompleteChanged in autocmds.lua
-- ("fuzzy" is omitted so buffer words don't outrank exact LSP prefix matches like console.log)
vim.o.autocomplete = true
vim.o.completeopt = "menu,menuone,noselect,popup"
vim.o.complete = ".,w,b,u"
vim.o.pumheight = 12
