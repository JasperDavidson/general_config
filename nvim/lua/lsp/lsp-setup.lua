local clangd_root_markers = { "compile_commands.json", ".clangd", "CMakeLists.txt", "Makefile", ".git" }

vim.lsp.config["clangd"] = {
	cmd = { "/opt/homebrew/opt/llvm/bin/clangd" },
	filetypes = { "c", "cpp" },
	root_markers = clangd_root_markers,
}
vim.lsp.config["clangd_cuda"] = {
	cmd = { "/opt/homebrew/opt/llvm/bin/clangd", "--header-insertion=never" },
	filetypes = { "cuda" },
	root_markers = clangd_root_markers,
}

vim.lsp.config["c0ls"] = {
	cmd = {
		"node",
		vim.fn.stdpath("data") .. "/c0-lsp/2.5.1/extension/server/out/server.js",
		"--stdio",
	},
	filetypes = { "c0" },
	root_markers = { "README.txt", "project.txt", ".git" },
}
vim.lsp.config["rust-analyzer"] = {
	cmd = { "rust-analyzer" },
	filetypes = { "rust" },
	root_markers = { "cargo.toml" },
}
vim.lsp.config["lua-ls"] = {
	cmd = { "lua-language-server" },
	filetypes = { "lua" },
	root_markers = { { ".luarc.json", ".luarc.jsonc" }, ".git" },
	settings = {
		Lua = {
			workspace = {
				library = vim.api.nvim_get_runtime_file("", true),
			},
		},
	},
}

vim.lsp.config["pyright"] = {
	cmd = { "pyright-langserver", "--stdio" },
	filetypes = { "python" },
	root_markers = { "pyproject.toml", "setup.py", "setup.cfg", "requirements.txt", ".git" },
	settings = {
		python = {
			analysis = {
				autoSearchPaths = true,
				useLibraryCodeForTypes = true,
			},
		},
	},
}
-- HRT's slang-server (same server as the vscode-slang extension); installed from
-- https://github.com/hudson-trading/slang-server/releases. Project config lives in .slang/server.json
vim.lsp.config["slang_server"] = {
	cmd = { vim.fn.stdpath("data") .. "/slang-server/v0.3.1/slang-server" },
	filetypes = { "systemverilog", "verilog" },
	root_dir = function(bufnr, on_dir)
		-- Loose homework folders have no .git; index just the file's folder instead of nothing
		on_dir(vim.fs.root(bufnr, { ".slang", ".git" }) or vim.fs.dirname(vim.api.nvim_buf_get_name(bufnr)))
	end,
	capabilities = {
		experimental = {
			-- Lets the server push `ifdef'd-out ranges (rendered in plugin/slang-server.lua)
			inactiveRegions = { inactiveRegions = true },
		},
	},
}

-- Verible stays only for its style lints (e.g. line length); slang-server does everything else
local verible_kept_capabilities = { codeActionProvider = true, textDocumentSync = true, positionEncoding = true }
vim.lsp.config["verible"] = {
	cmd = { "verible-verilog-ls", "--rules_config_search", "--rules=+line-length=length:80" },
	filetypes = { "systemverilog", "verilog" },
	root_markers = { "verible.filelist", ".rules.verible_lint", ".git" },
	on_init = function(client)
		-- This Verible release reports diagnostics via both LSP push and pull.
		client.server_capabilities.diagnosticProvider = nil
		for capability in pairs(client.server_capabilities) do
			if not verible_kept_capabilities[capability] then
				client.server_capabilities[capability] = nil
			end
		end
	end,
	handlers = {
		-- Slang reports syntax errors better; don't show them twice
		["textDocument/publishDiagnostics"] = function(err, result, ctx)
			result.diagnostics = vim.tbl_filter(function(d)
				return not d.message:match("^syntax error")
			end, result.diagnostics)
			vim.lsp.diagnostic.on_publish_diagnostics(err, result, ctx)
		end,
	},
}


vim.api.nvim_create_autocmd("LspAttach", {
	desc = "Use Treesitter semantic highlighting for CUDA",
	group = vim.api.nvim_create_augroup("cuda-lsp-highlighting", { clear = true }),
	callback = function(event)
		if vim.bo[event.buf].filetype ~= "cuda" then
			return
		end

		local bufnr = event.buf
		local client_id = event.data.client_id
		vim.schedule(function()
			vim.lsp.semantic_tokens.enable(false, { bufnr = bufnr, client_id = client_id })
		end)
	end,
})


vim.lsp.enable("clangd")
vim.lsp.enable("clangd_cuda")
vim.lsp.enable("c0ls")
vim.lsp.enable("rust-analyzer")
vim.lsp.enable("lua-ls")
vim.lsp.enable("pyright")
vim.lsp.enable("slang_server")
vim.lsp.enable("verible")
