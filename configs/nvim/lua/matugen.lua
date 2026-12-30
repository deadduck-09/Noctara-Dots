 local M = {}

function M.setup()
  require('base16-colorscheme').setup({
    base00 = '#1e100c',
    base01 = '#2b1c18',
    base02 = '#372622',
    base03 = '#ab8981',
    base04 = '#e4beb5',
    base05 = '#f9dcd5',
    base06 = '#f9dcd5',
    base07 = '#f9dcd5',
    base08 = '#ffb4ab',
    base09 = '#efc049',
    base0A = '#ffb4a2',
    base0B = '#ffb4a2',
    base0C = '#efc049',
    base0D = '#ffb4a2',
    base0E = '#ffb4a2',
    base0F = '#ffdbd2',
  })

  local hi = function(group, opts)
    vim.api.nvim_set_hl(0, group, opts)
  end

  -- telescope.nvim
  hi('TelescopeNormal',         { fg = '#f9dcd5',          bg = '#1e100c' })
  hi('TelescopeBorder',         { fg = '#ab8981',             bg = '#1e100c' })
  hi('TelescopePromptNormal',   { fg = '#f9dcd5',          bg = '#1e100c' })
  hi('TelescopePromptBorder',   { fg = '#ab8981',             bg = '#1e100c' })
  hi('TelescopePromptPrefix',   { fg = '#ffb4a2',             bg = '#1e100c' })
  hi('TelescopePromptCounter',  { fg = '#e4beb5',  bg = '#1e100c' })
  hi('TelescopePromptTitle',    { fg = '#1e100c',             bg = '#ffb4a2' })
  hi('TelescopePreviewTitle',   { fg = '#1e100c',             bg = '#ffb4a2' })
  hi('TelescopeResultsTitle',   { fg = '#1e100c',             bg = '#efc049' })
  hi('TelescopeSelection',      { fg = '#f9dcd5',          bg = '#372622' })
  hi('TelescopeSelectionCaret', { fg = '#ffb4a2',             bg = '#372622' })
  hi('TelescopeMatching',       { fg = '#ffb4a2',             bold = true })

  -- mini.pick
  hi('MiniPickNormal',         { fg = '#f9dcd5',          bg = '#1e100c' })
  hi('MiniPickBorder',         { fg = '#ab8981',             bg = '#1e100c' })
  hi('MiniPickPrompt',   { fg = '#f9dcd5',          bg = '#1e100c' })
  hi('MiniPickPromptPrefix',   { fg = '#ffb4a2',             bg = '#1e100c' })
  hi('MiniPickBorderText',    { fg = '#1e100c',             bg = '#ffb4a2' })
  hi('MiniPickMatchCurrent',      { fg = '#f9dcd5',          bg = '#372622' })
  hi('MiniPickPromptCaret', { fg = '#ffb4a2',             bg = '#372622' })
  hi('MiniPickMatchRanges',       { fg = '#ffb4a2',             bold = true })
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
