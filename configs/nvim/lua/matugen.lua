 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#151316',
    base01 = '#211f22',
    base02 = '#2c292c',
    base03 = '#968e98',
    base04 = '#cdc4ce',
    base05 = '#e7e1e5',
    base06 = '#e7e1e5',
    base07 = '#e7e1e5',
    base08 = '#ffb4ab',
    base09 = '#fab3ca',
    base0A = '#d1c1d8',
    base0B = '#dbbbf0',
    base0C = '#fab3ca',
    base0D = '#dbbbf0',
    base0E = '#d1c1d8',
    base0F = '#eeddf5',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e7e1e5',          bg = '#151316' })
  hi('TelescopeBorder',         { fg = '#968e98',             bg = '#151316' })
  hi('TelescopePromptNormal',   { fg = '#e7e1e5',          bg = '#151316' })
  hi('TelescopePromptBorder',   { fg = '#968e98',             bg = '#151316' })
  hi('TelescopePromptPrefix',   { fg = '#dbbbf0',             bg = '#151316' })
  hi('TelescopePromptCounter',  { fg = '#cdc4ce',  bg = '#151316' })
  hi('TelescopePromptTitle',    { fg = '#151316',             bg = '#dbbbf0' })
  hi('TelescopePreviewTitle',   { fg = '#151316',             bg = '#d1c1d8' })
  hi('TelescopeResultsTitle',   { fg = '#151316',             bg = '#fab3ca' })
  hi('TelescopeSelection',      { fg = '#e7e1e5',          bg = '#2c292c' })
  hi('TelescopeSelectionCaret', { fg = '#dbbbf0',             bg = '#2c292c' })
  hi('TelescopeMatching',       { fg = '#dbbbf0',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e7e1e5',          bg = '#151316' })
  hi('MiniPickBorder',         { fg = '#968e98',             bg = '#151316' })
  hi('MiniPickPrompt',   { fg = '#e7e1e5',          bg = '#151316' })
  hi('MiniPickPromptPrefix',   { fg = '#dbbbf0',             bg = '#151316' })
  hi('MiniPickBorderText',    { fg = '#151316',             bg = '#dbbbf0' })
  hi('MiniPickMatchCurrent',      { fg = '#e7e1e5',          bg = '#2c292c' })
  hi('MiniPickPromptCaret', { fg = '#dbbbf0',             bg = '#2c292c' })
  hi('MiniPickMatchRanges',       { fg = '#dbbbf0',             bold = true })
end

-- Register a signal handler for SIGUSR1 (matugen updates).
-- The handler re-requires this module, which re-runs the code below, so the
-- previous handle is stopped first; otherwise handlers double on every signal.
if _G.__matugen_signal then
  _G.__matugen_signal:stop()
  _G.__matugen_signal:close()
end

local signal = vim.uv.new_signal()
_G.__matugen_signal = signal
signal:start(
  'sigusr1',
  vim.schedule_wrap(function()
    package.loaded['matugen'] = nil
    require('matugen').setup()
  end)
)

return M
