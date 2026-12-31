vim.pack.add({ "https://github.com/nvim-lualine/lualine.nvim" })

require("lualine").setup({
	options = {
		-- Follows the active colorscheme (uses cendre's own lualine theme when on cendre)
		theme = "auto",
		globalstatus = true,
	},
})
