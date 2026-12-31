vim.pack.add({ "https://github.com/nvim-treesitter/nvim-treesitter" })

local treesitter = require("nvim-treesitter")

vim.treesitter.language.register("c", "c0")

-- Already-installed parsers are skipped. Other languages install on first use (below).
treesitter.install({
	"bash",
	"cmake",
	"cpp",
	"cuda",
	"diff",
	"go",
	"html",
	"json",
	"luadoc",
	"python",
	"rust",
	"systemverilog",
	"toml",
	"yaml",
})

-- vimtex relies on its own syntax highlighting (math detection, conceal)
local disabled = { latex = true }

local available
local function is_available(lang)
	if not available then
		available = {}
		for _, name in ipairs(treesitter.get_available()) do
			available[name] = true
		end
	end
	return available[lang]
end

-- nvim-treesitter only ships parsers and queries; highlighting has to be started per buffer
vim.api.nvim_create_autocmd("FileType", {
	desc = "Treesitter highlighting, installing missing parsers",
	group = vim.api.nvim_create_augroup("treesitter-highlight", { clear = true }),
	callback = function(event)
		local bufnr = event.buf
		local lang = vim.treesitter.language.get_lang(event.match)
		if not lang or disabled[lang] then
			return
		end

		if vim.treesitter.language.add(lang) then
			-- Parsers without a highlights query would only turn the regex syntax off
			if vim.treesitter.query.get(lang, "highlights") then
				vim.treesitter.start(bufnr, lang)
			end
		elseif is_available(lang) then
			treesitter.install(lang):await(vim.schedule_wrap(function()
				if vim.api.nvim_buf_is_valid(bufnr) and vim.treesitter.language.add(lang) then
					vim.treesitter.start(bufnr, lang)
				end
			end))
		end
	end,
})
