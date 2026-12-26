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

local wrapped_hover_clients = {}

local function is_empty_unocss_hover(result)
	if not result or not result.contents then
		return false
	end
	local raw = type(result.contents) == "table" and result.contents.value or result.contents
	if type(raw) ~= "string" then
		return false
	end
	local stripped = raw:gsub("^%s*```[%w_-]*%s*", ""):gsub("%s*```%s*$", "")
	return vim.trim(stripped) == "@layer utilities;"
end

local function dedupe_repeated_hover_docs(text)
	local last_fence_end
	local search_from = 1
	while true do
		local s, e = text:find("```", search_from, true)
		if not s then
			break
		end
		last_fence_end = e
		search_from = e + 1
	end
	local prefix, body = "", text
	if last_fence_end then
		prefix = text:sub(1, last_fence_end)
		body = text:sub(last_fence_end + 1)
	end
	local leading_ws, trimmed = body:match("^(%s*)(.*)$")
	trimmed = trimmed:gsub("%s+$", "")
	if trimmed == "" then
		return text
	end
	local lines = vim.split(trimmed, "\n", { plain = true })
	for split = 1, #lines - 1 do
		if lines[split] ~= "" then
			local first_trim = vim.trim(table.concat(lines, "\n", 1, split))
			local rest_trim = vim.trim(table.concat(lines, "\n", split + 1))
			if first_trim ~= "" and rest_trim ~= "" then
				local matches_all = true
				local pos = 1
				while pos <= #rest_trim do
					local ns = rest_trim:find("%S", pos)
					if not ns then
						break
					end
					if rest_trim:sub(ns, ns + #first_trim - 1) ~= first_trim then
						matches_all = false
						break
					end
					pos = ns + #first_trim
				end
				if matches_all and pos > #first_trim then
					return prefix .. leading_ws .. first_trim
				end
			end
		end
	end
	return text
end

local function normalize_vtsls_hover(result)
	if not result or not result.contents then
		return result
	end
	if type(result.contents) == "string" then
		result.contents = dedupe_repeated_hover_docs(result.contents)
	elseif type(result.contents) == "table" and type(result.contents.value) == "string" then
		result.contents.value = dedupe_repeated_hover_docs(result.contents.value)
	end
	return result
end

local function wrap_hover_filter(client)
	if wrapped_hover_clients[client.id] then
		return
	end
	if client.name ~= "unocss" and client.name ~= "vtsls" then
		return
	end
	wrapped_hover_clients[client.id] = true
	local orig_request = client.request
	client.request = function(self, method, params, handler, bufnr)
		if method == "textDocument/hover" and type(handler) == "function" then
			local orig_handler = handler
			handler = function(err, result, ctx, config)
				if not err and result then
					if self.name == "unocss" and is_empty_unocss_hover(result) then
						result = nil
					elseif self.name == "vtsls" then
						result = normalize_vtsls_hover(result)
					end
				end
				return orig_handler(err, result, ctx, config)
			end
		end
		return orig_request(self, method, params, handler, bufnr)
	end
end

-- vtsls emits optional-chaining edits on nullable receivers with filterText ".?.prop"
-- and insertText "?.prop", which breaks prefix filtering after typing "."; expose ".prop"
-- for matching and upgrade "." to "?." on accept
local function convert_completion_item(item)
	if type(item.filterText) == "string" and vim.startswith(item.filterText, ".?.") and item.label then
		return { word = "." .. item.label }
	end
	return {}
end

local lsp_attach_group = vim.api.nvim_create_augroup("config_lsp_attach", { clear = true })

vim.api.nvim_create_autocmd("CompleteDone", {
	group = lsp_attach_group,
	callback = function()
		if vim.v.event.reason ~= "accept" then
			return
		end
		local completed = vim.v.completed_item
		local lsp_item = vim.tbl_get(completed, "user_data", "nvim", "lsp", "completion_item")
		if
			not lsp_item
			or type(lsp_item.insertText) ~= "string"
			or not vim.startswith(lsp_item.insertText, "?.")
			or type(lsp_item.label) ~= "string"
			or completed.word ~= "." .. lsp_item.label
		then
			return
		end
		local bufnr = vim.api.nvim_get_current_buf()
		local row, col = unpack(vim.api.nvim_win_get_cursor(0))
		local dot_col = col - #lsp_item.label - 1
		if dot_col < 0 then
			return
		end
		local before = vim.api.nvim_buf_get_text(bufnr, row - 1, math.max(0, dot_col - 1), row - 1, dot_col + 1, {})[1]
		if before == "." or (before and before:sub(-1) == "." and before:sub(1, 1) ~= "?") then
			vim.api.nvim_buf_set_text(bufnr, row - 1, dot_col, row - 1, dot_col + 1, { "?." })
		end
	end,
})

vim.api.nvim_create_autocmd("LspAttach", {
	group = lsp_attach_group,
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

		wrap_hover_filter(client)

		-- Enable native 0.12/0.13 LSP completion with trigger-character autotrigger
		if client:supports_method("textDocument/completion", buf) then
			vim.lsp.completion.enable(true, client.id, buf, {
				autotrigger = true,
				convert = convert_completion_item,
			})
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
