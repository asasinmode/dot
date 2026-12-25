-- Diagnostics configuration
vim.diagnostic.config({
	underline = true,
	update_in_insert = false,
	virtual_text = { spacing = 4, prefix = "●" },
	severity_sort = true,
	float = { border = "rounded" },
	signs = {
		text = {
			[vim.diagnostic.severity.ERROR] = "",
			[vim.diagnostic.severity.WARN] = "",
			[vim.diagnostic.severity.HINT] = "",
			[vim.diagnostic.severity.INFO] = "",
		},
	},
})

-- Mason manages external LSP/formatter binaries and prepends $MASON/bin to PATH automatically
require("mason").setup({
	ui = {
		border = "rounded",
		width = 0.8,
		height = 0.8,
	},
})

-- Minimal auto-install set. Other Mason packages used by this config:
--   json-lsp, yaml-language-server, css-lsp, html-lsp, vue-language-server,
--   vtsls, unocss-language-server, oxlint, oxfmt, sqlfluff
local ensure_installed = {
	"lua-language-server",
	"stylua",
}

if #vim.api.nvim_list_uis() > 0 then
	local mr = require("mason-registry")
	local function install_missing()
		for _, name in ipairs(ensure_installed) do
			if mr.has_package(name) then
				local pkg = mr.get_package(name)
				if not pkg:is_installed() then
					pkg:install()
				end
			end
		end
	end
	if mr.refresh then
		mr.refresh(install_missing)
	else
		install_missing()
	end
end

-- Shared capabilities advertised to all language servers
vim.lsp.config("*", {
	capabilities = {
		workspace = {
			fileOperations = {
				didRename = true,
				willRename = true,
			},
		},
		textDocument = {
			completion = {
				completionItem = {
					snippetSupport = true,
				},
			},
		},
	},
})

-- Explicitly register each lsp/<server>.lua via vim.lsp.config() so user overrides beat
-- nvim-lspconfig's bundled lsp/<server>.lua (which appears later on runtimepath and would
-- otherwise win during rtp file merging)
local servers = {
	"lua_ls",
	"jsonls",
	"yamlls",
	"cssls",
	"html",
	"vue_ls",
	"vtsls",
	"unocss",
	"oxlint",
}

local lsp_dir = vim.fs.joinpath(vim.fn.stdpath("config"), "lsp")
for _, server in ipairs(servers) do
	local cfg = dofile(vim.fs.joinpath(lsp_dir, server .. ".lua"))
	if type(cfg) == "table" and next(cfg) ~= nil then
		vim.lsp.config(server, cfg)
	end
end

vim.lsp.enable(servers)

-- Servers whose built-in formatting is disabled in favor of conform.nvim (oxfmt)
local disable_formatting = {
	vtsls = true,
	vue_ls = true,
	jsonls = true,
	yamlls = true,
	astro = true,
}

vim.api.nvim_create_autocmd("LspAttach", {
	group = vim.api.nvim_create_augroup("config_lsp_attach", { clear = true }),
	callback = function(ev)
		local client = vim.lsp.get_client_by_id(ev.data.client_id)
		local buf = ev.buf
		if not client then
			return
		end

		if disable_formatting[client.name] then
			client.server_capabilities.documentFormattingProvider = false
		end
		if client.name == "yamlls" and client.settings and client.settings.yaml and client.settings.yaml.format then
			client.settings.yaml.format.enable = false
		end

		-- Enable native 0.12/0.13 LSP completion with trigger-character autotrigger
		if client:supports_method("textDocument/completion", buf) then
			vim.lsp.completion.enable(true, client.id, buf, { autotrigger = true })
			vim.bo[buf].complete = "o,.,w,b,u"
		end

		local function lmap(mode, lhs, rhs, opts)
			opts = vim.tbl_extend("force", { buffer = buf, silent = true }, opts or {})
			vim.keymap.set(mode, lhs, rhs, opts)
		end

		if client:supports_method("textDocument/definition", buf) then
			lmap("n", "gd", function()
				Snacks.picker.lsp_definitions()
			end, { desc = "Go to definition" })
		end

		-- nowait prevents waiting on Neovim's built-in gr* LSP mappings
		lmap("n", "gr", function()
			Snacks.picker.lsp_references()
		end, { nowait = true, desc = "Go to references" })

		if client:supports_method("textDocument/implementation", buf) then
			lmap("n", "gI", function()
				Snacks.picker.lsp_implementations()
			end, { desc = "Go to implementation" })
		end

		lmap("n", "gD", vim.lsp.buf.declaration, { desc = "Go to declaration" })
		lmap("n", "K", vim.lsp.buf.hover, { desc = "Hover documentation" })

		if client:supports_method("textDocument/signatureHelp", buf) then
			lmap("n", "gK", vim.lsp.buf.signature_help, { desc = "Signature help" })
		end

		if client:supports_method("textDocument/rename", buf) then
			lmap("n", "<leader>rn", vim.lsp.buf.rename, { desc = "Rename symbol" })
		end

		if client:supports_method("textDocument/codeAction", buf) then
			lmap({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, { desc = "Code action" })
			lmap("n", "<leader>cA", function()
				vim.lsp.buf.code_action({
					context = {
						only = { "source" },
						diagnostics = {},
					},
				})
			end, { desc = "Source action" })
		end
	end,
})
