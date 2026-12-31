-- Neovim port of HRT's vscode-slang extension. The LSP itself is configured in lua/lsp/lsp-setup.lua;
-- this adds the official slang-server.nvim plugin (hierarchy, cells, search, waveforms) plus the
-- VS Code-only extras: inactive `ifdef dimming, Expand Macros, Auto-configure, code lenses, inlay hints.
vim.pack.add({
	"https://github.com/MunifTanjim/nui.nvim",
	"https://github.com/hudson-trading/slang-server.nvim",
})

require("slang-server").setup({
	-- <leader>vh hierarchy, <leader>vs search hierarchy, <leader>va select active instance
	keymaps = { enable_defaults = true },
	search = { picker = "snacks" },
})

-- Inactive preprocessor regions (vscode: slang.inactiveRegions.style = "opacity")

local inactive_ns = vim.api.nvim_create_namespace("slang-server-inactive")

local function set_inactive_hl()
	local normal = vim.api.nvim_get_hl(0, { name = "Normal", link = false })
	if not (normal.fg and normal.bg) then
		vim.api.nvim_set_hl(0, "SlangServerInactive", { link = "Comment", default = true })
		return
	end
	-- Fake vscode's 0.55 opacity by mixing the text color into the background
	local opacity = 0.55
	local blended = 0
	for shift = 16, 0, -8 do
		local fg = bit.band(bit.rshift(normal.fg, shift), 0xff)
		local bg = bit.band(bit.rshift(normal.bg, shift), 0xff)
		blended = blended + bit.lshift(math.floor(fg * opacity + bg * (1 - opacity) + 0.5), shift)
	end
	vim.api.nvim_set_hl(0, "SlangServerInactive", { fg = blended, default = true })
end

set_inactive_hl()
vim.api.nvim_create_autocmd("ColorScheme", {
	group = vim.api.nvim_create_augroup("slang-server-inactive-hl", { clear = true }),
	callback = set_inactive_hl,
})

local function byte_col(bufnr, row, col, encoding)
	local line = vim.api.nvim_buf_get_lines(bufnr, row, row + 1, false)[1] or ""
	return vim.str_byteindex(line, encoding, math.min(col, vim.str_utfindex(line, encoding)), false)
end

vim.lsp.handlers["textDocument/inactiveRegions"] = function(_, params, ctx)
	local bufnr = vim.uri_to_bufnr(params.uri)
	local client = vim.lsp.get_client_by_id(ctx.client_id)
	if not client or not vim.api.nvim_buf_is_loaded(bufnr) then
		return
	end

	vim.api.nvim_buf_clear_namespace(bufnr, inactive_ns, 0, -1)
	local line_count = vim.api.nvim_buf_line_count(bufnr)
	for _, region in ipairs(params.regions) do
		local start_row = region.start.line
		local end_row = math.min(region["end"].line, line_count - 1)
		if start_row < line_count then
			vim.api.nvim_buf_set_extmark(bufnr, inactive_ns, start_row, 0, {
				end_row = end_row,
				end_col = byte_col(bufnr, end_row, region["end"].character, client.offset_encoding),
				hl_group = "SlangServerInactive",
				-- Above treesitter (100) and semantic tokens (125-127) so the dimming wins
				priority = 200,
				strict = false,
			})
		end
	end
end

-- Extra :SlangServer subcommands for the vscode commands the nvim plugin doesn't ship

local capabilities = require("slang-server._lsp.capabilities")
local subcommands = require("slang-server._commands")

subcommands.expandMacros = {
	desc = "Diff the current file against its macro-expanded version",
	required_commands = { "slang.expandMacros" },
	context = capabilities.get_current_context,
	impl = function(_, _, bufnr)
		local src = vim.api.nvim_buf_get_name(bufnr)
		-- Keep the basename so the diff buffer gets the same filetype
		local dst = vim.fs.joinpath(vim.fn.tempname(), vim.fs.basename(src))
		vim.fn.mkdir(vim.fs.dirname(dst), "p")

		local command = { title = "Expand Macros", command = "slang.expandMacros", arguments = { { src = src, dst = dst } } }
		capabilities.get_client(bufnr):exec_cmd(command, { bufnr = bufnr }, function(err, ok)
			if err or not ok then
				vim.notify("slang-server: failed to expand macros", vim.log.levels.ERROR)
				return
			end
			local win = vim.fn.bufwinid(bufnr)
			if win ~= -1 then
				vim.api.nvim_set_current_win(win)
			end
			vim.cmd("vertical diffsplit " .. vim.fn.fnameescape(dst))
			vim.bo.readonly = true
			vim.bo.bufhidden = "wipe"
		end)
	end,
}

subcommands.autoConfigure = {
	desc = "Discover index and include dirs and save them to .slang/server.json",
	required_commands = { "slang.autoConfigure" },
	context = capabilities.get_current_context,
	impl = function(_, _, bufnr)
		local command = { title = "Auto-configure", command = "slang.autoConfigure", arguments = {} }
		capabilities.get_client(bufnr):exec_cmd(command, { bufnr = bufnr }, function(err)
			if err then
				vim.notify("slang-server: " .. err.message, vim.log.levels.ERROR)
			else
				vim.notify("slang-server: saved .slang/server.json")
			end
		end)
	end,
}

subcommands.serverConfig = {
	desc = "Open the workspace .slang/server.json",
	required_commands = {},
	context = capabilities.get_current_context,
	impl = function(_, _, bufnr)
		local root = capabilities.get_client(bufnr).root_dir
		vim.cmd.edit(vim.fn.fnameescape(vim.fs.joinpath(root, ".slang", "server.json")))
	end,
}

subcommands.restart = {
	desc = "Restart the language server",
	required_commands = {},
	context = capabilities.get_current_context,
	impl = function()
		vim.cmd("lsp restart slang_server")
	end,
}

-- slang-server only pushes codeLens/inlayHint refreshes when the active instance changes, so after a
-- new compilation the "top.u_foo (N)" lenses wouldn't appear until the next edit
for _, name in ipairs({ "setTopLevel", "setBuildFile" }) do
	local impl = subcommands[name].impl
	subcommands[name].impl = function(args, opts, bufnr)
		local client = capabilities.get_client(bufnr)
		vim.api.nvim_create_autocmd("LspRequest", {
			callback = function(event)
				local request = event.data.request
				if event.data.client_id ~= client.id or request.method ~= "workspace/executeCommand" then
					return
				end
				if request.type == "complete" then
					local ctx = { client_id = client.id }
					vim.lsp.handlers["workspace/codeLens/refresh"](nil, nil, ctx)
					vim.lsp.handlers["workspace/inlayHint/refresh"](nil, nil, ctx)
				end
				return request.type ~= "pending" -- delete the autocmd once the command finishes
			end,
		})
		impl(args, opts, bufnr)
	end
end

-- Code lenses (active instance pickers), inlay hints, and buffer keymaps

vim.api.nvim_create_autocmd("LspAttach", {
	desc = "Enable slang-server code lenses, inlay hints and keymaps",
	group = vim.api.nvim_create_augroup("slang-server-attach", { clear = true }),
	callback = function(event)
		local client = vim.lsp.get_client_by_id(event.data.client_id)
		if not client or client.name ~= "slang_server" then
			return
		end
		local bufnr = event.buf

		if client:supports_method("textDocument/codeLens", bufnr) then
			vim.lsp.codelens.enable(true, { bufnr = bufnr })
		end
		if client:supports_method("textDocument/inlayHint", bufnr) then
			vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
		end

		local function map(lhs, rhs, desc)
			vim.keymap.set("n", lhs, rhs, { buffer = bufnr, desc = desc })
		end
		map("<leader>vl", vim.lsp.codelens.run, "Run code lens")
		map("<leader>vm", "<cmd>SlangServer expandMacros<cr>", "Expand macros (diff)")
		map("<leader>vt", "<cmd>SlangServer setTopLevel<cr>", "Set top level to this file")
		map("<leader>vc", "<cmd>SlangServer serverConfig<cr>", "Open .slang/server.json")
		map("<leader>vd", vim.lsp.buf.incoming_calls, "Trace drivers (cone)")
		map("<leader>ti", function()
			vim.lsp.inlay_hint.enable(not vim.lsp.inlay_hint.is_enabled({ bufnr = bufnr }), { bufnr = bufnr })
		end, "Toggle inlay hints")
	end,
})
