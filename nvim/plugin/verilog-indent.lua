local indent_dir

vim.pack.add({
	{
		src = "https://github.com/Wenutu/vim-verilog-mode",
		name = "vim-verilog-mode",
	},
}, {
	confirm = false,
	load = function(plugin)
		indent_dir = vim.fs.joinpath(plugin.path, "indent")
	end,
})

vim.api.nvim_create_autocmd("FileType", {
	desc = "Use comprehensive Verilog and SystemVerilog indentation",
	group = vim.api.nvim_create_augroup("verilog-indentation", { clear = true }),
	pattern = { "verilog", "systemverilog" },
	callback = function(event)
		local script = vim.fs.joinpath(indent_dir, event.match .. ".vim")
		vim.api.nvim_buf_call(event.buf, function()
			vim.b.did_indent = nil
			vim.cmd("source " .. vim.fn.fnameescape(script))
			vim.bo[event.buf].indentexpr = "v:lua.require'core.verilog-indent'.indent()"
		end)
	end,
})
