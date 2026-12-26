-- TypeScript/JavaScript/Vue language server with optional Mason TS plugins for Vue and Astro
local function mason_pkg_path(pkg, subpath)
	local root = vim.env.MASON or vim.fs.joinpath(vim.fn.stdpath("data"), "mason")
	local path = vim.fs.normalize(vim.fs.joinpath(root, "packages", pkg, subpath))
	if vim.uv.fs_stat(path) then
		return path
	end
	return nil
end

local global_plugins = {}

local vue_plugin = mason_pkg_path("vue-language-server", "node_modules/@vue/language-server")
if vue_plugin then
	global_plugins[#global_plugins + 1] = {
		name = "@vue/typescript-plugin",
		location = vue_plugin,
		languages = { "vue", "markdown" },
		configNamespace = "typescript",
		enableForWorkspaceTypeScriptVersions = true,
	}
end

-- Guarded so machines without astro-language-server installed don't error
local astro_plugin = mason_pkg_path("astro-language-server", "node_modules/@astrojs/ts-plugin")
if astro_plugin then
	global_plugins[#global_plugins + 1] = {
		name = "@astrojs/ts-plugin",
		location = astro_plugin,
		enableForWorkspaceTypeScriptVersions = true,
	}
end

local typescript_settings = {
	updateImportsOnFileMove = { enabled = "always" },
	suggest = {
		completeFunctionCalls = true,
	},
}

return {
	filetypes = {
		"javascript",
		"javascriptreact",
		"typescript",
		"typescriptreact",
		"vue",
	},
	settings = {
		complete_function_calls = true,
		vtsls = {
			autoUseWorkspaceTsdk = true,
			experimental = {
				completion = {
					enableServerSideFuzzyMatch = false,
				},
			},
			tsserver = {
				globalPlugins = global_plugins,
			},
		},
		typescript = typescript_settings,
		javascript = vim.deepcopy(typescript_settings),
	},
}
