local indent_settings = {
	-- Two space languages
	lua = { shiftwidth = 2, softtabstop = 2, tabstop = 2, expandtab = true },
	nix = { shiftwidth = 2, softtabstop = 2, tabstop = 2, expandtab = true },
	wgsl = { shiftwidth = 2, softtabstop = 2, tabstop = 2, expandtab = true },
	c0 = { shiftwidth = 2, softtabstop = 2, tabstop = 2, expandtab = true, cindent = true },
	bril = { shiftwidth = 2, softtabstop = 2, tabstop = 2, expandtab = true },
	systemverilog = { shiftwidth = 2, softtabstop = 2, tabstop = 2, textwidth = 80, expandtab = true },
	verilog = { shiftwidth = 2, softtabstop = 2, tabstop = 2, textwidth = 80, expandtab = true },

	-- Four space languages
	python = { shiftwidth = 4, softtabstop = 4, expandtab = true },
	c = { shiftwidth = 4, softtabstop = 4, expandtab = true },
	cpp = { shiftwidth = 4, softtabstop = 4, expandtab = true },
	cuda = { shiftwidth = 4, softtabstop = 4, tabstop = 4, expandtab = true, cindent = true },

	-- Languages with real tabs
	make = { shiftwidth = 4, softtabstop = 4, expandtab = false },
}

vim.api.nvim_create_autocmd("FileType", {
	desc = "Apply correct formatting for different file types",
	group = vim.api.nvim_create_augroup("indentation-rules", { clear = true }),

	-- Use keys from settings table as parameters
	pattern = vim.tbl_keys(indent_settings),
	callback = function(event)
		local settings = indent_settings[event.match]

		if settings then
			for key, value in pairs(settings) do
				vim.bo[event.buf][key] = value
			end
		end
	end,
})

-- Highlight when yanking text
vim.api.nvim_create_autocmd("TextYankPost", {
	desc = "Highlight when yanking text",
	group = vim.api.nvim_create_augroup("highlight-yank", { clear = true }),
	callback = function()
		vim.hl.on_yank()
	end,
})

local explorer_quit_pending = false

vim.api.nvim_create_autocmd("QuitPre", {
	desc = "Quit instead of restoring a file behind the explorer",
	group = vim.api.nvim_create_augroup("quit-last-explorer", { clear = true }),
	callback = function()
		if explorer_quit_pending or not Snacks or #Snacks.picker.get({ source = "explorer" }) == 0 then
			return
		end

		for _, win in ipairs(vim.api.nvim_list_wins()) do
			local buf = vim.api.nvim_win_get_buf(win)
			if not vim.bo[buf].filetype:match("^snacks_") then
				return
			end
		end

		explorer_quit_pending = true
		vim.schedule(function()
			local ok, err = pcall(vim.cmd.quitall)
			explorer_quit_pending = false
			if not ok then
				vim.notify(err, vim.log.levels.ERROR)
			end
		end)
	end,
})
