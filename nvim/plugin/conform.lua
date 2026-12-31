vim.pack.add({ "https://github.com/stevearc/conform.nvim" })

-- .sve files contain `protected (encrypted) blocks that formatting destroys
local function is_protected(bufnr)
	return vim.api.nvim_buf_get_name(bufnr):match("%.sve$") ~= nil
end

require("conform").setup({
	notify_on_error = false,
	format_on_save = function(bufnr)
		local disable_filetypes = {}
		if disable_filetypes[vim.bo[bufnr].filetype] or is_protected(bufnr) then
			return nil
		else
			return {
				timeout_ms = 500,
				lsp_format = "fallback",
			}
		end
	end,
	formatters_by_ft = {
		lua = { "stylua" },
		c = { "clang-format" },
		cpp = { "clang-format" },
		objcpp = { "clang-format" },
		cuda = { "clang-format" },
		python = { "ruff_format" },
		systemverilog = { "verible" },
		verilog = { "verible" },
		bril = { "bril" },
	},
	formatters = {
		bril = {
			format = function(_, _, lines, callback)
				callback(nil, require("core.bril-format").format(lines))
			end,
		},
		verible = {
			command = vim.fn.stdpath("config") .. "/bin/verible-format",
			prepend_args = { "--column_limit=80", "--try_wrap_long_lines" },
		},
	},
})

vim.keymap.set("", "<leader>f", function()
	if is_protected(0) then
		vim.notify("Refusing to format encrypted .sve file", vim.log.levels.WARN)
		return
	end
	require("conform").format({ async = true, lsp_format = "fallback" })
end, { desc = "[F]ormat buffer" })
