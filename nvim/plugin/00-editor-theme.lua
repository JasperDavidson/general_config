vim.pack.add({ "https://github.com/Aejkatappaja/cendre" })
require("cendre").setup({ background = "hard" })

-- Extra themes to switch between on the fly (<leader>sc)
vim.pack.add({
	"https://github.com/oskarnurm/koda.nvim", -- koda-light, koda-dark, koda-moss, koda-glade
	"https://github.com/EdenEast/nightfox.nvim", -- dayfox, dawnfox (light) + dark variants
	"https://github.com/metalelf0/kintsugi-nvim", -- kintsugi-dark, kintsugi-flared
})

-- Restores the last picked theme (cendre otherwise) and recolors WezTerm + tmux to match
require("core.terminal-sync").setup("cendre")

--vim.pack.add({
--	"https://github.com/daedlock/matugen.nvim",
--})

--vim.pack.add({
--	"https://github.com/oskarnurm/koda.nvim",
--})
-- require("koda").setup({ transparent = true })
--vim.cmd("colorscheme koda-moss")

--vim.pack.add({
--  "https://github.com/metalelf0/kintsugi-nvim"
--})
--vim.cmd("colorscheme kintsugi-flared")

--require("matugen").setup({
--	colors_path = "~/.config/matugen/colors.json",
--})
--vim.cmd.colorscheme("matugen")

---- Allow for transparency
--vim.api.nvim_set_hl(0, "Normal", { bg = "none" })
--vim.api.nvim_set_hl(0, "NormalFloat", { bg = "none" })
