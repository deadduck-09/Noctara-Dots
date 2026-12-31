require("gigi.core")
require("gigi.lazy")

-- Theme is generated into lua/matugen.lua by Noctalia's Neovim template.
local ok, matugen = pcall(require, "matugen")
if ok then matugen.setup() end
