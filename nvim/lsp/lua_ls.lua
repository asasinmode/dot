-- Lua language server (workspace Neovim/vim.uv types are supplied by lazydev.nvim)
return {
	settings = {
		Lua = {
			workspace = {
				checkThirdParty = false,
			},
			completion = {
				callSnippet = "Replace",
			},
		},
	},
}
