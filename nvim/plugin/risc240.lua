-- RISC240 (18-240) style fixes, applied automatically on every write.
-- Matches the course style checker: no tabs, no lines over 80 characters.
--   * Tabs become spaces (8-column tab stops, so alignment looks the same).
--   * A long comment-only line is wrapped onto extra comment lines.
--   * A long code line with a trailing comment has the comment moved onto
--     its own line(s) above the instruction.
-- Only runs on .asm files somewhere under a directory named 18240.

local MAX = 80

local function wrap(indent, text)
	local prefix = string.rep(" ", indent) .. "; "
	local width = MAX - #prefix
	local out, cur = {}, ""
	for word in text:gmatch("%S+") do
		if cur == "" then
			cur = word
		elseif #cur + 1 + #word <= width then
			cur = cur .. " " .. word
		else
			table.insert(out, prefix .. cur)
			cur = word
		end
	end
	if cur ~= "" then
		table.insert(out, prefix .. cur)
	end
	return out
end

local function fix_lines(lines)
	local out = {}
	for _, line in ipairs(lines) do
		line = line:gsub("%s+$", "")
		local semi = line:find(";", 1, true)
		if #line <= MAX or not semi then
			table.insert(out, line) -- long code with no comment is left for you
		else
			local code = line:sub(1, semi - 1):gsub("%s+$", "")
			local comment = line:sub(semi + 1)
			if code == "" then
				vim.list_extend(out, wrap(#line:match("^ *"), comment))
			else
				vim.list_extend(out, wrap(8, comment))
				table.insert(out, code)
			end
		end
	end
	return out
end

vim.api.nvim_create_autocmd("BufWritePre", {
	group = vim.api.nvim_create_augroup("risc240_style", { clear = true }),
	pattern = { "*/18240/*.asm" },
	callback = function(args)
		local buf = args.buf
		vim.bo[buf].expandtab = true
		vim.bo[buf].tabstop = 8
		vim.bo[buf].shiftwidth = 8
		vim.api.nvim_buf_call(buf, function()
			local view = vim.fn.winsaveview()
			vim.cmd("silent! keepjumps %retab")
			local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
			local fixed = fix_lines(lines)
			if not vim.deep_equal(lines, fixed) then
				vim.api.nvim_buf_set_lines(buf, 0, -1, false, fixed)
			end
			vim.fn.winrestview(view)
		end)
	end,
})
