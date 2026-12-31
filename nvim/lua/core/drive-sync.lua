-- Mirror local folders into Google Drive (via Drive for Desktop) on save
local drive_root = vim.fn.expand("~/Library/CloudStorage/GoogleDrive-jjdavids@andrew.cmu.edu/My Drive/")

-- Never mirrored: machine-specific or generated files
local default_excludes = { ".DS_Store", "__pycache__/", ".pytest_cache/" }

-- local_base: folder to mirror; drive_path: destination relative to drive_root;
-- exclude: extra rsync patterns, also protected from --delete on the Drive side
local sync_pairs = {
    {
        local_base = "/Users/jasperdavidson/code/school/10414/hw3/",
        drive_path = "10714/hw3/",
        exclude = { ".venv/", "build/", "*.so", "compile_commands.json" },
    },
}

local function sync(pair)
    local cmd = { "rsync", "-a", "--delete" }
    for _, pattern in ipairs(vim.list_extend(vim.deepcopy(default_excludes), pair.exclude or {})) do
        table.insert(cmd, "--exclude=" .. pattern)
    end
    vim.list_extend(cmd, { pair.local_base, drive_root .. pair.drive_path })

    vim.system(cmd, { text = true }, function(result)
        if result.code ~= 0 then
            vim.schedule(function()
                vim.notify("Drive sync FAILED (" .. pair.drive_path .. "): " .. result.stderr, vim.log.levels.ERROR)
            end)
        end
    end)
end

local group = vim.api.nvim_create_augroup("drive-sync", { clear = true })
for _, pair in ipairs(sync_pairs) do
    vim.api.nvim_create_autocmd("BufWritePost", {
        group = group,
        pattern = pair.local_base .. "**",
        callback = function()
            sync(pair)
        end,
    })
end

-- Manually sync after changes made outside nvim (git pull, terminal edits, ...)
vim.api.nvim_create_user_command("DriveSync", function()
    for _, pair in ipairs(sync_pairs) do
        sync(pair)
    end
end, { desc = "Mirror all Drive sync pairs now" })
