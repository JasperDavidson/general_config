local M = {}

local function word_set(words)
	local result = {}
	for word in words:gmatch("%S+") do
		result[word] = true
	end
	return result
end

local explicit_openers = word_set([[
	begin case casex casez class clocking config covergroup fork function generate
	interface macromodule module package primitive program property randcase
	randsequence sequence specify table task checker
]])

local explicit_closers = word_set([[
	end endcase endclass endclocking endconfig endfunction endgenerate endgroup
	endinterface endmodule endpackage endprimitive endprogram endproperty
	endsequence endspecify endtable endtask endchecker join join_any join_none
]])

local statement_openers = word_set([[
	always always_comb always_ff always_latch do else final for foreach forever
	if initial repeat while
]])

local function strip_comments_and_strings(line)
	line = line:gsub('"[^"\\]*(\\.[^"\\]*)*"', '""')
	line = line:gsub("/%*.-%*/", "")
	line = line:gsub("//.*$", "")
	return line
end

local keyword_groups = {}

local function add_keyword_group(openers, closers)
	local group = {
		openers = word_set(openers),
		closers = word_set(closers),
	}
	for closer in pairs(group.closers) do
		keyword_groups[closer] = group
	end
end

add_keyword_group("begin", "end")
add_keyword_group("case casex casez randcase", "endcase")
add_keyword_group("class", "endclass")
add_keyword_group("clocking", "endclocking")
add_keyword_group("config", "endconfig")
add_keyword_group("covergroup", "endgroup")
add_keyword_group("function", "endfunction")
add_keyword_group("generate", "endgenerate")
add_keyword_group("interface", "endinterface")
add_keyword_group("module macromodule", "endmodule")
add_keyword_group("package", "endpackage")
add_keyword_group("primitive", "endprimitive")
add_keyword_group("program", "endprogram")
add_keyword_group("property", "endproperty")
add_keyword_group("sequence randsequence", "endsequence")
add_keyword_group("specify", "endspecify")
add_keyword_group("table", "endtable")
add_keyword_group("task", "endtask")
add_keyword_group("checker", "endchecker")
add_keyword_group("fork", "join join_any join_none")

local function matching_keyword_indent(keyword, current_line)
	local group = keyword_groups[keyword]
	if not group then
		return nil
	end

	local depth = 1
	for line_number = current_line - 1, 1, -1 do
		local words = {}
		for word in strip_comments_and_strings(vim.fn.getline(line_number)):gmatch("[%a_][%w_$]*") do
			words[#words + 1] = word
		end
		for index = #words, 1, -1 do
			local word = words[index]
			if group.closers[word] then
				depth = depth + 1
			elseif group.openers[word] then
				depth = depth - 1
				if depth == 0 then
					return vim.fn.indent(line_number)
				end
			end
		end
	end
end

local delimiter_pairs = {
	[")"] = "(",
	["]"] = "[",
	["}"] = "{",
}

local function matching_delimiter_indent(delimiter, current_line)
	local opener = delimiter_pairs[delimiter]
	if not opener then
		return nil
	end

	local depth = 1
	for line_number = current_line - 1, 1, -1 do
		local line = strip_comments_and_strings(vim.fn.getline(line_number))
		for index = #line, 1, -1 do
			local character = line:sub(index, index)
			if character == delimiter then
				depth = depth + 1
			elseif character == opener then
				depth = depth - 1
				if depth == 0 then
					return vim.fn.indent(line_number)
				end
			end
		end
	end
end

local function opens_scope(line)
	line = strip_comments_and_strings(line)
	if line:match("^%s*$") then
		return false
	end

	local depth = 0
	for word in line:gmatch("[%a_][%w_$]*") do
		if explicit_closers[word] then
			depth = math.max(depth - 1, 0)
		elseif explicit_openers[word] then
			depth = depth + 1
		end
	end

	for delimiter in line:gmatch("[{}()]") do
		if delimiter == "{" or delimiter == "(" then
			depth = depth + 1
		else
			depth = math.max(depth - 1, 0)
		end
	end

	if depth > 0 then
		return true
	end

	local first_word = line:match("^%s*([%a_][%w_$]*)")
	return statement_openers[first_word] == true and not line:match(";%s*$")
end

function M.indent()
	local current_line = strip_comments_and_strings(vim.fn.getline(vim.v.lnum))
	local closing_keyword = current_line:match("^%s*([%a_][%w_$]*)")
	local matching_indent = matching_keyword_indent(closing_keyword, vim.v.lnum)
	if matching_indent then
		return matching_indent
	end

	local closing_delimiter = current_line:match("^%s*([%]%)}])")
	matching_indent = matching_delimiter_indent(closing_delimiter, vim.v.lnum)
	if matching_indent then
		return matching_indent
	end

	local base_indent
	if vim.bo.filetype == "systemverilog" then
		base_indent = vim.fn.SystemVerilogModeIndent(vim.v.lnum)
	else
		base_indent = vim.fn.VerilogModeIndent(vim.v.lnum)
	end

	local previous_line = vim.fn.prevnonblank(vim.v.lnum - 1)
	if previous_line == 0 or not opens_scope(vim.fn.getline(previous_line)) then
		return base_indent
	end

	return vim.fn.indent(previous_line) + vim.fn.shiftwidth()
end

return M
