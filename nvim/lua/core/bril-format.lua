-- Indentation for Bril, matching bril2txt: labels at column 0, instructions
-- indented. (bril2txt itself can't be the formatter: it drops all comments.)
local M = {}

local WIDTH = 2

-- Net bracket depth change, ignoring char literals, strings and comments.
local function depth_change(line)
	line = line:gsub("'\\?.'", ""):gsub('"[^"]*"', ""):gsub("#.*$", "")
	local _, opens = line:gsub("[{(]", "")
	local _, closes = line:gsub("[})]", "")
	return opens - closes
end

local function indent_at(depth, text)
	if text:match("^%.") then
		return 0
	elseif text:match("^[})]") then
		depth = depth - 1
	end
	return math.max(depth, 0) * WIDTH
end

function M.format(lines)
	local out, depth = {}, 0
	for i, line in ipairs(lines) do
		local text = vim.trim(line)
		out[i] = text == "" and "" or (" "):rep(indent_at(depth, text)) .. text
		depth = math.max(depth + depth_change(text), 0)
	end
	return out
end

function M.indentexpr()
	local depth = 0
	for _, line in ipairs(vim.api.nvim_buf_get_lines(0, 0, vim.v.lnum - 1, false)) do
		depth = math.max(depth + depth_change(line), 0)
	end
	return indent_at(depth, vim.trim(vim.fn.getline(vim.v.lnum)))
end

return M
