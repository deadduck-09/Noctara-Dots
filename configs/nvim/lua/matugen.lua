 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#10150c',
    base01 = '#1c2118',
    base02 = '#272b22',
    base03 = '#8a9481',
    base04 = '#c0cab5',
    base05 = '#e0e4d6',
    base06 = '#e0e4d6',
    base07 = '#e0e4d6',
    base08 = '#ffb4ab',
    base09 = '#4ddbd1',
    base0A = '#add193',
    base0B = '#8cda5b',
    base0C = '#4ddbd1',
    base0D = '#8cda5b',
    base0E = '#add193',
    base0F = '#c9eead',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#e0e4d6',          bg = '#10150c' })
  hi('TelescopeBorder',         { fg = '#8a9481',             bg = '#10150c' })
  hi('TelescopePromptNormal',   { fg = '#e0e4d6',          bg = '#10150c' })
  hi('TelescopePromptBorder',   { fg = '#8a9481',             bg = '#10150c' })
  hi('TelescopePromptPrefix',   { fg = '#8cda5b',             bg = '#10150c' })
  hi('TelescopePromptCounter',  { fg = '#c0cab5',  bg = '#10150c' })
  hi('TelescopePromptTitle',    { fg = '#10150c',             bg = '#8cda5b' })
  hi('TelescopePreviewTitle',   { fg = '#10150c',             bg = '#add193' })
  hi('TelescopeResultsTitle',   { fg = '#10150c',             bg = '#4ddbd1' })
  hi('TelescopeSelection',      { fg = '#e0e4d6',          bg = '#272b22' })
  hi('TelescopeSelectionCaret', { fg = '#8cda5b',             bg = '#272b22' })
  hi('TelescopeMatching',       { fg = '#8cda5b',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#e0e4d6',          bg = '#10150c' })
  hi('MiniPickBorder',         { fg = '#8a9481',             bg = '#10150c' })
  hi('MiniPickPrompt',   { fg = '#e0e4d6',          bg = '#10150c' })
  hi('MiniPickPromptPrefix',   { fg = '#8cda5b',             bg = '#10150c' })
  hi('MiniPickBorderText',    { fg = '#10150c',             bg = '#8cda5b' })
  hi('MiniPickMatchCurrent',      { fg = '#e0e4d6',          bg = '#272b22' })
  hi('MiniPickPromptCaret', { fg = '#8cda5b',             bg = '#272b22' })
  hi('MiniPickMatchRanges',       { fg = '#8cda5b',             bold = true })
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
