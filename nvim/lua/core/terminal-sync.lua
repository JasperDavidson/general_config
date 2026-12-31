-- Push the active colorscheme out to WezTerm and tmux so the whole terminal matches.
-- Everything lives in stdpath("state")/theme so the last pick survives restarts:
--   colorscheme   name of the last colorscheme, loaded on startup
--   wezterm.json  read by wezterm.lua, which watches it and reloads on change
--   tmux.conf     sourced here on change and at the end of ~/.tmux.conf
local M = {}

local dir = vim.fn.stdpath("state") .. "/theme"
local files = {
	name = dir .. "/colorscheme",
	wezterm = dir .. "/wezterm.json",
	tmux = dir .. "/tmux.conf",
}

local function hl(name, key)
	local value = vim.api.nvim_get_hl(0, { name = name, link = false })[key]
	return value and ("#%06x"):format(value) or nil
end

local function is_dark(color)
	local r, g, b = tonumber(color:sub(2, 3), 16), tonumber(color:sub(4, 5), 16), tonumber(color:sub(6, 7), 16)
	return 0.299 * r + 0.587 * g + 0.114 * b < 128
end

-- Only rewrite when the content changed so WezTerm doesn't reload for nothing.
local function write(path, content)
	local old = vim.fn.filereadable(path) == 1 and table.concat(vim.fn.readfile(path), "\n") or nil
	if old == content then
		return false
	end
	vim.fn.writefile(vim.split(content, "\n"), path)
	return true
end

local function palette()
	local bg, fg = hl("Normal", "bg"), hl("Normal", "fg")
	if not bg or not fg then
		return nil -- transparent theme: leave the terminal alone
	end
	local sel = hl("Visual", "bg") or hl("CursorLine", "bg") or fg
	local dim = hl("Comment", "fg") or hl("LineNr", "fg") or fg
	local cursor = hl("Cursor", "bg")
	local accent = (cursor and cursor ~= fg) and cursor or hl("Function", "fg") or fg

	local ansi, brights = {}, {}
	for i = 0, 7 do
		ansi[i + 1] = vim.g["terminal_color_" .. i]
		brights[i + 1] = vim.g["terminal_color_" .. (i + 8)]
	end
	if #vim.tbl_keys(ansi) < 8 or #vim.tbl_keys(brights) < 8 then
		-- No terminal palette from the theme: derive one from its highlights.
		local dark = is_dark(bg)
		ansi = {
			dark and sel or fg,
			hl("DiagnosticError", "fg") or fg,
			hl("String", "fg") or fg,
			hl("DiagnosticWarn", "fg") or fg,
			hl("Function", "fg") or fg,
			hl("Statement", "fg") or fg,
			hl("Type", "fg") or fg,
			dark and fg or sel,
		}
		brights = vim.list_extend({ dim }, ansi, 2, 8)
	end

	return { bg = bg, fg = fg, sel = sel, dim = dim, accent = accent, cursor = cursor or fg, ansi = ansi, brights = brights }
end

-- Tell WezTerm to reload its config (and so wezterm.json) via a user var it listens for.
-- Wrapped in tmux's passthrough escape when running inside tmux.
local function notify_wezterm()
	if #vim.api.nvim_list_uis() == 0 then
		vim.api.nvim_create_autocmd("UIEnter", { once = true, callback = notify_wezterm })
		return
	end
	local seq = ("\027]1337;SetUserVar=nvim_theme=%s\007"):format(vim.base64.encode(tostring(vim.uv.hrtime())))
	if vim.env.TMUX then
		seq = "\027Ptmux;" .. seq:gsub("\027", "\027\027") .. "\027\\"
	end
	vim.api.nvim_ui_send(seq)
end

function M.sync()
	local p = palette()
	if not p then
		return
	end
	vim.fn.mkdir(dir, "p")

	local wezterm_changed = write(
		files.wezterm,
		vim.json.encode({
			foreground = p.fg,
			background = p.bg,
			cursor_bg = p.cursor,
			cursor_border = p.cursor,
			cursor_fg = p.bg,
			selection_bg = p.sel,
			selection_fg = p.fg,
			ansi = p.ansi,
			brights = p.brights,
		})
	)
	if wezterm_changed then
		notify_wezterm()
	end

	local tmux = table.concat({
		('set -g status-style "bg=%s,fg=%s"'):format(p.bg, p.dim),
		('setw -g window-status-format "#[bg=%s,fg=%s] #I: #W #{?window_end_flag,#[fg=%s] +,}"'):format(p.bg, p.dim, p.dim),
		('setw -g window-status-current-format "#[bg=%s,fg=%s,bold] #I: #W #{?window_end_flag,#[bg=%s,fg=%s,nobold] +,}"'):format(
			p.sel,
			p.fg,
			p.bg,
			p.dim
		),
		('set -g pane-border-style "fg=%s"'):format(p.sel),
		('set -g pane-active-border-style "fg=%s"'):format(p.accent),
		('set -g message-style "bg=%s,fg=%s"'):format(p.sel, p.fg),
		('set -g mode-style "bg=%s,fg=%s"'):format(p.sel, p.accent),
	}, "\n")
	if write(files.tmux, tmux) and vim.fn.executable("tmux") == 1 then
		vim.system({ "tmux", "source-file", files.tmux })
	end
end

-- Load the last colorscheme picked, falling back to `default`, and keep the terminal in sync.
function M.setup(default)
	local group = vim.api.nvim_create_augroup("terminal-sync", { clear = true })
	vim.api.nvim_create_autocmd("ColorSchemePre", {
		group = group,
		callback = function()
			-- Themes that don't set these would otherwise inherit the previous theme's palette.
			for i = 0, 15 do
				vim.g["terminal_color_" .. i] = nil
			end
		end,
	})
	vim.api.nvim_create_autocmd("ColorScheme", {
		group = group,
		callback = function(args)
			vim.fn.mkdir(dir, "p")
			vim.fn.writefile({ args.match }, files.name)
			M.sync()
		end,
	})

	local saved = vim.fn.filereadable(files.name) == 1 and vim.fn.readfile(files.name)[1] or nil
	if not (saved and pcall(vim.cmd.colorscheme, saved)) then
		vim.cmd.colorscheme(default)
	end
end

return M
