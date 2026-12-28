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

local function skip_css_atom(css, i)
	local c = css:sub(i, i)
	local len = #css
	if c == "/" and css:sub(i + 1, i + 1) == "*" then
		local close = css:find("*/", i + 2, true)
		return close and (close + 2) or (len + 1)
	elseif c == '"' or c == "'" then
		local quote = c
		i = i + 1
		while i <= len do
			local ch = css:sub(i, i)
			if ch == "\\" then
				i = i + 2
			elseif ch == quote then
				return i + 1
			else
				i = i + 1
			end
		end
		return len + 1
	end
	return nil
end

local function extract_last_css_layer(css)
	local len = #css
	local i = 1
	local last_body
	local last_end
	while i <= len do
		local next_i = skip_css_atom(css, i)
		if next_i then
			i = next_i
		elseif css:sub(i, i + 5) == "@layer" then
			local after = css:sub(i + 6, i + 6)
			if after:match("[%s{]") then
				local j = i + 6
				while j <= len do
					local next_j = skip_css_atom(css, j)
					local ch = css:sub(j, j)
					if next_j then
						j = next_j
					elseif ch == ";" then
						i = j + 1
						break
					elseif ch == "{" then
						local body_start = j + 1
						local depth = 1
						local k = body_start
						while k <= len and depth > 0 do
							local next_k = skip_css_atom(css, k)
							local bch = css:sub(k, k)
							if next_k then
								k = next_k
							elseif bch == "{" then
								depth = depth + 1
								k = k + 1
							elseif bch == "}" then
								depth = depth - 1
								if depth == 0 then
									last_body = css:sub(body_start, k - 1)
									last_end = k
								end
								k = k + 1
							else
								k = k + 1
							end
						end
						i = k
						break
					else
						j = j + 1
					end
				end
				if j > len then
					break
				end
			else
				i = i + 6
			end
		else
			i = i + 1
		end
	end
	if last_body then
		local trailing = css:sub(last_end + 1):gsub("/%*.-%*/", "")
		if vim.trim(trailing) == "" then
			return last_body
		end
	end
	return css
end

local function format_css_declaration(text)
	local trimmed = vim.trim(text)
	if trimmed == "" then
		return nil
	end
	local prop, val = trimmed:match("^([%w_%-]+)%s*:%s*(.+)$")
	if prop and val then
		return prop .. ": " .. val
	end
	return trimmed
end

local function format_css_block(css)
	local out = {}
	local len = #css
	local i = 1
	local seg_start = 1
	local depth = 0
	local paren_depth = 0
	while i <= len do
		local next_i = skip_css_atom(css, i)
		if next_i then
			i = next_i
		else
			local ch = css:sub(i, i)
			if ch == "(" then
				paren_depth = paren_depth + 1
				i = i + 1
			elseif ch == ")" then
				if paren_depth > 0 then
					paren_depth = paren_depth - 1
				end
				i = i + 1
			elseif paren_depth == 0 and ch == "{" then
				local header = vim.trim(css:sub(seg_start, i - 1))
				local indent = string.rep("  ", depth)
				if header ~= "" then
					table.insert(out, indent .. header .. " {")
				else
					table.insert(out, indent .. "{")
				end
				depth = depth + 1
				i = i + 1
				seg_start = i
			elseif paren_depth == 0 and ch == ";" then
				local decl = format_css_declaration(css:sub(seg_start, i - 1))
				if decl then
					table.insert(out, string.rep("  ", depth) .. decl .. ";")
				end
				i = i + 1
				seg_start = i
			elseif paren_depth == 0 and ch == "}" then
				local tail = format_css_declaration(css:sub(seg_start, i - 1))
				if tail then
					table.insert(out, string.rep("  ", depth) .. tail)
				end
				if depth > 0 then
					depth = depth - 1
				end
				table.insert(out, string.rep("  ", depth) .. "}")
				i = i + 1
				seg_start = i
			else
				i = i + 1
			end
		end
	end
	local rest = format_css_declaration(css:sub(seg_start))
	if rest then
		table.insert(out, string.rep("  ", depth) .. rest)
	end
	return table.concat(out, "\n")
end

local function normalize_unocss_hover(result)
	if not result or not result.contents then
		return nil
	end
	local is_table = type(result.contents) == "table"
	local raw = is_table and result.contents.value or result.contents
	if type(raw) ~= "string" then
		return result
	end
	local lang, body = raw:match("^%s*```([%w_-]*)[ \t]*\r?\n?(.-)\r?\n?%s*```%s*$")
	local css = body or raw
	css = extract_last_css_layer(css)
	css = css:gsub("/%*%s*layer:.-%*/", "")
	css = css:gsub("@layer%s+[^;{]*;", "")
	css = vim.trim(css)
	if css == "" then
		return nil
	end
	css = format_css_block(css)
	local formatted = lang and string.format("```%s\n%s\n```", lang, css) or css
	if is_table then
		result.contents.value = formatted
	else
		result.contents = formatted
	end
	return result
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
					if self.name == "unocss" then
						result = normalize_unocss_hover(result)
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
