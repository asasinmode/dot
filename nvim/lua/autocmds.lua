local function augroup(name)
	return vim.api.nvim_create_augroup("config_" .. name, { clear = true })
end

-- Safety net alongside Neovim 0.13's native libuv autoread file watchers
vim.api.nvim_create_autocmd({ "FocusGained", "TermClose", "TermLeave" }, {
	group = augroup("checktime"),
	callback = function()
		if vim.o.buftype ~= "nofile" and vim.fn.getcmdwintype() == "" then
			vim.cmd("checktime")
		end
	end,
})

-- Briefly highlight yanked text (vim.hl.hl_op replaces deprecated vim.hl.on_yank in 0.13)
vim.api.nvim_create_autocmd("TextYankPost", {
	group = augroup("highlight_yank"),
	callback = function()
		vim.hl.hl_op()
	end,
})

-- Equalize splits across tabs when the terminal window is resized
vim.api.nvim_create_autocmd("VimResized", {
	group = augroup("resize_splits"),
	callback = function()
		local current_tab = vim.fn.tabpagenr()
		vim.cmd("tabdo wincmd =")
		vim.cmd("tabnext " .. current_tab)
	end,
})

-- Restore the last cursor position when reopening a buffer
vim.api.nvim_create_autocmd("BufReadPost", {
	group = augroup("last_loc"),
	callback = function(ev)
		local exclude = { "gitcommit" }
		local buf = ev.buf
		if vim.tbl_contains(exclude, vim.bo[buf].filetype) or vim.b[buf].last_loc then
			return
		end
		vim.b[buf].last_loc = true
		local mark = vim.api.nvim_buf_get_mark(buf, '"')
		local lcount = vim.api.nvim_buf_line_count(buf)
		if mark[1] > 0 and mark[1] <= lcount then
			pcall(vim.api.nvim_win_set_cursor, 0, mark)
		end
	end,
})

-- Wrap lines and enable spellchecking for real prose files (skip LSP hover/preview floats)
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("wrap_spell"),
	pattern = { "gitcommit", "markdown" },
	callback = function(ev)
		if vim.bo[ev.buf].buftype ~= "" or vim.api.nvim_win_get_config(0).relative ~= "" then
			return
		end
		vim.opt_local.wrap = true
		vim.opt_local.spell = true
	end,
})

-- Show raw markdown syntax in real files, while preserving conceallevel=2 (concealed code fences)
-- inside LSP hover/preview floats
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("markdown_conceal"),
	pattern = "markdown",
	callback = function(ev)
		if vim.bo[ev.buf].buftype ~= "" or vim.api.nvim_win_get_config(0).relative ~= "" then
			return
		end
		vim.opt_local.conceallevel = 0
	end,
})

-- Remove stray "n:>" comment continuation so nested lines don't insert ">" in web filetypes
vim.api.nvim_create_autocmd("FileType", {
	group = augroup("web_comments"),
	pattern = { "css", "scss", "less", "vue", "html" },
	callback = function(ev)
		vim.bo[ev.buf].comments = vim.bo[ev.buf].comments:gsub("n:>,?", "")
	end,
})

-- Keep native autocompletion out of prompts and snacks input/picker windows
vim.api.nvim_create_autocmd({ "BufEnter", "FileType" }, {
	group = augroup("disable_prompt_autocomplete"),
	callback = function(ev)
		local ft = vim.bo[ev.buf].filetype
		if vim.bo[ev.buf].buftype == "prompt" or ft == "snacks_input" or ft == "snacks_picker_input" then
			vim.bo[ev.buf].autocomplete = false
		end
	end,
})

-- Auto-select the first completion menu item without inserting text into the buffer
-- (native 'autocomplete' otherwise forces noselect unless "preinsert" inserts inline text)
do
	local group = augroup("autocomplete_select_first")
	local last_key = nil

	vim.api.nvim_create_autocmd("CompleteChanged", {
		group = group,
		callback = function()
			local info = vim.fn.complete_info({ "selected", "pum_visible", "items" })
			if info.pum_visible ~= 1 or info.selected ~= -1 or #info.items == 0 then
				return
			end
			local pos = vim.api.nvim_win_get_cursor(0)
			local first = info.items[1] and info.items[1].word or ""
			local key = pos[1] .. ":" .. pos[2] .. ":" .. #info.items .. ":" .. first
			if last_key == key then
				return
			end
			last_key = key
			vim.schedule(function()
				if not vim.startswith(vim.api.nvim_get_mode().mode, "i") then
					return
				end
				local current = vim.fn.complete_info({ "selected", "pum_visible", "items" })
				if current.pum_visible == 1 and current.selected == -1 and #current.items > 0 then
					vim.api.nvim_select_popupmenu_item(0, false, false, {})
				end
			end)
		end,
	})

	vim.api.nvim_create_autocmd({ "CompleteDone", "InsertLeave" }, {
		group = group,
		callback = function()
			last_key = nil
		end,
	})
end

-- Remove the initial empty buffer (e.g. left behind by snacks explorer on `nvim .`) once a real file buffer is opened
do
	local function is_empty_unnamed_buf(buf)
		if not vim.api.nvim_buf_is_valid(buf) then
			return false
		end
		local bo = vim.bo[buf]
		if not bo.buflisted or bo.buftype ~= "" or bo.modified then
			return false
		end
		if vim.api.nvim_buf_get_name(buf) ~= "" or vim.api.nvim_buf_line_count(buf) > 1 then
			return false
		end
		local first = vim.api.nvim_buf_get_lines(buf, 0, 1, false)[1]
		return first == nil or first == ""
	end

	local group = augroup("drop_initial_empty_buf")
	vim.api.nvim_create_autocmd("VimEnter", {
		group = group,
		once = true,
		callback = function()
			local listed = vim.tbl_filter(function(b)
				return vim.bo[b].buflisted and vim.bo[b].buftype == ""
			end, vim.api.nvim_list_bufs())
			if #listed ~= 1 or not is_empty_unnamed_buf(listed[1]) then
				return
			end
			local initial_buf = listed[1]
			local watcher
			watcher = vim.api.nvim_create_autocmd("BufEnter", {
				group = group,
				callback = function(ev)
					if not vim.api.nvim_buf_is_valid(initial_buf) or not vim.bo[initial_buf].buflisted then
						vim.api.nvim_del_autocmd(watcher)
						return
					end
					if ev.buf == initial_buf then
						return
					end
					local bo = vim.bo[ev.buf]
					if not bo.buflisted or bo.buftype ~= "" or vim.api.nvim_buf_get_name(ev.buf) == "" then
						return
					end
					if not is_empty_unnamed_buf(initial_buf) then
						vim.api.nvim_del_autocmd(watcher)
						return
					end
					local opened_buf = ev.buf
					vim.schedule(function()
						if not vim.api.nvim_buf_is_valid(initial_buf) or not is_empty_unnamed_buf(initial_buf) then
							pcall(vim.api.nvim_del_autocmd, watcher)
							return
						end
						if #vim.fn.win_findbuf(initial_buf) > 0 then
							return
						end
						if not vim.api.nvim_buf_is_valid(opened_buf) or not vim.bo[opened_buf].buflisted then
							return
						end
						pcall(vim.api.nvim_buf_delete, initial_buf, { force = false })
						pcall(vim.api.nvim_del_autocmd, watcher)
					end)
				end,
			})
		end,
	})
end

-- Delete leftover empty temp ShaDa files (https://github.com/neovim/neovim/issues/8587)
vim.api.nvim_create_autocmd("VimLeavePre", {
	group = augroup("cleanup_shada_temp"),
	callback = function()
		local shada_dir = vim.fs.joinpath(vim.fn.stdpath("data"), "shada")
		if not vim.uv.fs_stat(shada_dir) then
			return
		end
		local status = 0
		for _, f in ipairs(vim.fn.globpath(shada_dir, "*tmp*", false, true)) do
			local stat = vim.uv.fs_stat(f)
			if stat and stat.type == "file" and vim.tbl_isempty(vim.fn.readfile(f)) then
				status = status + vim.fn.delete(f)
			end
		end
		if status ~= 0 then
			vim.notify("Could not delete empty temporary ShaDa files.", vim.log.levels.ERROR)
			-- Guard getchar() so headless exits never hang waiting for input
			if #vim.api.nvim_list_uis() > 0 then
				vim.fn.getchar()
			end
		end
	end,
	desc = "Delete empty temp ShaDa files",
})
