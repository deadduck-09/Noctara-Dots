 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#161217',
    base01 = '#221e24',
    base02 = '#2d292e',
    base03 = '#968e98',
    base04 = '#cdc3ce',
    base05 = '#e8e0e8',
    base06 = '#e8e0e8',
    base07 = '#e8e0e8',
    base08 = '#ffb4ab',
    base09 = '#f4b7bb',
    base0A = '#d1c1d9',
    base0B = '#ddb9f7',
    base0C = '#f4b7bb',
    base0D = '#ddb9f7',
    base0E = '#d1c1d9',
    base0F = '#eeddf5',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e8e0e8',          bg = '#161217' })
  hi('TelescopeBorder',         { fg = '#968e98',             bg = '#161217' })
  hi('TelescopePromptNormal',   { fg = '#e8e0e8',          bg = '#161217' })
  hi('TelescopePromptBorder',   { fg = '#968e98',             bg = '#161217' })
  hi('TelescopePromptPrefix',   { fg = '#ddb9f7',             bg = '#161217' })
  hi('TelescopePromptCounter',  { fg = '#cdc3ce',  bg = '#161217' })
  hi('TelescopePromptTitle',    { fg = '#161217',             bg = '#ddb9f7' })
  hi('TelescopePreviewTitle',   { fg = '#161217',             bg = '#d1c1d9' })
  hi('TelescopeResultsTitle',   { fg = '#161217',             bg = '#f4b7bb' })
  hi('TelescopeSelection',      { fg = '#e8e0e8',          bg = '#2d292e' })
  hi('TelescopeSelectionCaret', { fg = '#ddb9f7',             bg = '#2d292e' })
  hi('TelescopeMatching',       { fg = '#ddb9f7',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e8e0e8',          bg = '#161217' })
  hi('MiniPickBorder',         { fg = '#968e98',             bg = '#161217' })
  hi('MiniPickPrompt',   { fg = '#e8e0e8',          bg = '#161217' })
  hi('MiniPickPromptPrefix',   { fg = '#ddb9f7',             bg = '#161217' })
  hi('MiniPickBorderText',    { fg = '#161217',             bg = '#ddb9f7' })
  hi('MiniPickMatchCurrent',      { fg = '#e8e0e8',          bg = '#2d292e' })
  hi('MiniPickPromptCaret', { fg = '#ddb9f7',             bg = '#2d292e' })
  hi('MiniPickMatchRanges',       { fg = '#ddb9f7',             bold = true })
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
