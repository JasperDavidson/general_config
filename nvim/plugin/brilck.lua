-- Bril diagnostics: syntax errors from bril2json, type errors from brilck.
-- Checks the buffer contents, so unsaved edits are covered too.

local ns = vim.api.nvim_create_namespace("brilck")
local jobs = {} -- bufnr -> the check currently running

local function parse_errors(stderr, last_line)
	local expected = {}
	for token in stderr:gmatch("\n%s*%* ([%u_]+)") do
		if not vim.list_contains(expected, token) then
			table.insert(expected, token)
		end
	end
	local suffix = #expected > 0 and ("; expected " .. table.concat(expected, ", ")) or ""

	local found, row, col = stderr:match("No terminal matches '(.-)' in the current parser context, at line (%d+) col (%d+)")
	if found then
		return { { row = tonumber(row), col = tonumber(col), message = ("syntax error: unexpected '%s'"):format(found) .. suffix } }
	elseif stderr:find("Unexpected end-of-input", 1, true) then
		return { { row = last_line, col = 1, message = "syntax error: unexpected end of file" .. suffix } }
	end
	return {}
end

local function type_errors(stderr)
	local errors = {}
	for row, col, message in stderr:gmatch("(%d+):(%d+): ([^\n]+)") do
		table.insert(errors, { row = tonumber(row), col = tonumber(col), message = message })
	end
	return errors
end

local function check(buf)
	for _, exe in ipairs({ "bril2json", "brilck" }) do
		if vim.fn.executable(exe) == 0 then
			vim.notify_once(exe .. " not found on PATH; no Bril diagnostics", vim.log.levels.WARN)
			return
		end
	end

	if jobs[buf] and not jobs[buf]:is_closing() then
		jobs[buf]:kill("sigterm")
	end

	local tick = vim.api.nvim_buf_get_changedtick(buf)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)

	local function publish(source, result, errors)
		if not vim.api.nvim_buf_is_valid(buf) or vim.api.nvim_buf_get_changedtick(buf) ~= tick then
			return
		end
		if result.code ~= 0 and #errors == 0 then
			-- The tool itself crashed: show why rather than looking error-free.
			errors = { { row = 1, col = 1, message = source .. " failed: " .. vim.trim(result.stderr) } }
		end
		vim.diagnostic.set(ns, buf, vim.tbl_map(function(e)
			local code = (lines[e.row] or ""):sub(e.col):match("^[^;#]*"):gsub("%s+$", "")
			return {
				lnum = e.row - 1,
				col = e.col - 1,
				end_col = e.col - 1 + #code,
				message = e.message,
				source = source,
				severity = vim.diagnostic.severity.ERROR,
			}
		end, errors))
	end

	jobs[buf] = vim.system(
		{ "bril2json", "-p" },
		{ stdin = table.concat(lines, "\n") .. "\n", text = true },
		vim.schedule_wrap(function(parsed)
			if parsed.signal ~= 0 then
				return -- replaced by a newer check
			elseif parsed.code ~= 0 then
				publish("bril2json", parsed, parse_errors(parsed.stderr, #lines))
				return
			end
			vim.system(
				{ "brilck" },
				{ stdin = parsed.stdout, text = true },
				vim.schedule_wrap(function(checked)
					publish("brilck", checked, type_errors(checked.stderr))
				end)
			)
		end)
	)
end

vim.api.nvim_create_autocmd({ "BufReadPost", "BufWritePost", "InsertLeave", "TextChanged" }, {
	desc = "Check Bril programs with brilck",
	group = vim.api.nvim_create_augroup("brilck", { clear = true }),
	pattern = "*.bril",
	callback = function(args)
		-- changedtick still moves right after BufReadPost, which would make the
		-- result look stale, so wait for the event to finish.
		vim.schedule(function()
			if vim.api.nvim_buf_is_valid(args.buf) then
				check(args.buf)
			end
		end)
	end,
})
