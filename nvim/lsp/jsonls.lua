-- JSON language server using SchemaStore schemas; formatting is handled by conform.nvim (oxfmt)
return {
	init_options = {
		provideFormatter = false,
	},
	settings = {
		json = {
			format = { enable = false },
			validate = { enable = true },
		},
	},
	before_init = function(_, config)
		config.settings = config.settings or {}
		config.settings.json = config.settings.json or {}
		config.settings.json.schemas = require("schemastore").json.schemas()
	end,
}
