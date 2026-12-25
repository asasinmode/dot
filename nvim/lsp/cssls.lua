-- CSS language server; ignore Tailwind/UnoCSS at-rules and defer formatting to conform.nvim (oxfmt)
return {
	init_options = {
		provideFormatter = false,
	},
	settings = {
		css = {
			lint = {
				unknownAtRules = "ignore",
			},
		},
	},
}
