-- YAML language server with telemetry disabled and SchemaStore schemas (formatting via conform.nvim/oxfmt)
return {
	settings = {
		redhat = { telemetry = { enabled = false } },
		yaml = {
			keyOrdering = false,
			format = { enable = false },
			validate = true,
			schemaStore = {
				-- Disable built-in schemaStore so SchemaStore.nvim schemas are used exclusively
				enable = false,
				-- Avoid TypeError: Cannot read properties of undefined (reading 'length')
				url = "",
			},
		},
	},
	before_init = function(_, config)
		config.settings = config.settings or {}
		config.settings.yaml = config.settings.yaml or {}
		config.settings.yaml.schemas = require("schemastore").yaml.schemas()
	end,
}
