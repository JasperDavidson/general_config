vim.pack.add({'https://github.com/nvim-mini/mini.pairs'})
require('mini.pairs').setup({
	modes = { command = true },
})

vim.api.nvim_create_autocmd('FileType', {
	pattern = 'systemverilog',
	callback = function(event)
		vim.keymap.set('i', "'", "'", { buffer = event.buf })
	end,
})
