-- Disable unused built-in runtime plugins to trim startup time
for _, plugin in ipairs({
	"gzip",
	"tarPlugin",
	"tutor_mode_plugin",
	"zipPlugin",
	"netrw",
	"netrwPlugin",
}) do
	vim.g["loaded_" .. plugin] = 1
end

require("options")
require("autocmds")
require("keymaps")
require("statusline")
require("plugins")
require("lsp")
