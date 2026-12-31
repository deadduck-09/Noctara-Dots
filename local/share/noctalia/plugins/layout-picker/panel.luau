-- Umbriel layout picker: arrows preview, Enter keeps, Esc restores.
local layouts = {} -- filled from the "#@" lines in layout.toml

-- Line format:  #@ Name | hint | key=value key=value
-- "mode" and "position" are shorthands; other keys are under [layout], e.g.
-- master.default_width_fraction=0.7. "art=" picks the preview, "tabs=true" tabs.
local function parse(text)
  local list = {}
  for name, hint, opts in text:gmatch("\n#@([^|\n]+)|([^|\n]*)|([^\n]+)") do
    local item = { name = name:match("^%s*(.-)%s*$"), hint = hint:match("^%s*(.-)%s*$"), set = {} }
    for k, value in opts:gmatch("([%w_%.]+)=([^%s]+)") do
      local key = k
      if key == "art" then item.art = value
      elseif key == "run" then item.run = value
      elseif key == "tabs" then item.tabs = value == "true"
      else
        if key == "position" then key = "master.position" end
        local sub, last = key:match("^(.*)%.([^%.]+)$")
        table.insert(item.set, { section = sub and ("layout." .. sub) or "layout",
          key = last or key, value = value })
        if key == "mode" then item.mode = value end
        if key == "master.position" then item.pos = value end
      end
    end
    if not item.art then
      local by_mode = { scrolling = "scroll", dwindle = "dwindle", stacking = "float",
        master = item.pos or "left" }
      item.art = item.tabs and "tabs" or by_mode[item.mode] or "grid"
    end
    table.insert(list, item)
  end
  return list
end

local select, keep
local index, original, path, kept = 1, nil, nil, false

local function literal(v)
  if tonumber(v) or v == "true" or v == "false" then return v end
  return '"' .. v .. '"'
end

-- Applies all of a card's settings in one pass over the file.
local function rewrite(text, item)
  local want, found, out, section = {}, {}, {}, ""
  for _, s in ipairs(item.set) do
    want[s.section] = want[s.section] or {}
    want[s.section][s.key] = literal(s.value)
  end
  local headers = {}
  for raw in text:gmatch("([^\n]*)\n?") do
    local line = raw
    local header = line:match("^%s*%[([^%]]+)%]")
    if header then section = header end
    local key = line:match("^%s*([%w_]+)%s*=")
    if key and want[section] and want[section][key] then
      line = key .. " = " .. want[section][key]
      found[section .. "." .. key] = true
    end
    table.insert(out, line)
    if header then headers[header] = #out end
  end
  -- Add anything that was missing.
  for _, s in ipairs(item.set) do
    if not found[s.section .. "." .. s.key] then
      local new = s.key .. " = " .. literal(s.value)
      if headers[s.section] then new = "[" .. s.section .. "]\n" .. new
        out[headers[s.section]] = new
      else table.insert(out, "\n[" .. s.section .. "]\n" .. new) end
      headers[s.section] = nil
    end
  end
  return table.concat(out, "\n")
end

-- Reads the file once into { ["layout.mode"] = "scrolling", ... }
local function settings(text)
  local values, section = {}, ""
  for line in text:gmatch("[^\n]+") do
    local header = line:match("^%s*%[([^%]]+)%]")
    if header then section = header end
    local key, value = line:match("^%s*([%w_]+)%s*=%s*([^#]*)")
    if key then values[section .. "." .. key] = value:match('^"?(.-)"?%s*$') end
  end
  return values
end

local scale = 1

local function box(w, h, main)
  return ui.box({ width = math.floor(w * scale), height = math.floor(h * scale), radius = 4,
    fill = main and "primary/0.7" or "on_surface/0.25" })
end
local function row(children) return ui.row({ gap = 4 }, children) end
local function col(children) return ui.column({ gap = 4 }, children) end

local function art(kind)
  if kind == "scroll" then
    return row({ box(22, 80), box(94, 80, true), box(22, 80) })
  elseif kind == "dwindle" then
    return row({ box(71, 80, true), col({ box(71, 38), row({ box(33, 38), box(34, 38) }) }) })
  elseif kind == "left" then
    return row({ box(88, 80, true), col({ box(54, 38), box(54, 38) }) })
  elseif kind == "right" then
    return row({ col({ box(54, 38), box(54, 38) }), box(88, 80, true) })
  elseif kind == "center" then
    return row({ col({ box(32, 38), box(32, 38) }), box(74, 80, true), col({ box(32, 38), box(32, 38) }) })
  elseif kind == "tabs" then
    return col({ row({ box(46, 8, true), box(46, 8), box(46, 8) }), box(146, 68, true) })
  end
  if kind == "grid" then
    return col({ row({ box(71, 38, true), box(71, 38) }), row({ box(71, 38), box(71, 38) }) })
  end
  return row({ box(46, 56), box(62, 72, true), box(30, 50) })
end

local draw

local function apply()
  noctalia.writeFile(path, rewrite(original, layouts[index]))
end

select = function(i)
  if not original then return end
  local new = (i - 1) % #layouts + 1
  if new == index then return end
  -- Slide in from the side being moved towards.
  local forward = (new - index) % #layouts <= #layouts / 2
  index = new
  if ANIMATE then
    from, elapsed, frames = forward and 90 or -90, 0, 0
    draw()
    panel.setNeedsFrameTick(true)
  else
    apply()
    draw()
  end
end

keep = function()
  if not original then return end
  local item = layouts[index]
  apply()
  kept = true
  -- Wait for Umbriel to reload before changing the tab display.
  local display = item.tabs and "tabbed" or "normal"
  if item.mode == "master" then
    noctalia.runAsync("sleep 0.4; umbriel msg column-set-display " .. display)
  end
  if item.run then noctalia.runAsync("sleep 0.4; " .. item.run) end
  panel.close()
end

local function card(i, centre)
  local item = layouts[i]
  scale = centre and 1.7 or 0.9
  local w = math.floor(146 * scale)
  return ui.column({ key = item.name, width = w + 28, padding = 14, gap = 8, radius = 16,
    align = "center", opacity = centre and 1 or 0.45,
    fill = centre and "primary/0.2" or "surface_variant/0.4",
    onClick = function() if centre then keep() else select(i) end end }, {
    ui.column({ width = w, height = math.floor(80 * scale), align = "center", clip = true }, { art(item.art) }),
    ui.label({ text = item.name, fontWeight = "bold", fontSize = centre and 20 or 13 }),
    ui.label({ text = item.hint, fontSize = centre and 13 or 10, color = "on_surface_variant" }),
  })
end

local ANIMATE = true -- set to false to turn the slide off
local DURATION = 180 -- milliseconds
local cards, dots -- built once per selection, reused on every frame
local elapsed, frames, from = 0, 0, 0

-- Cheap: only wraps the existing cards at a new position.
local function show(x)
  panel.render(ui.column({ padding = 16, gap = 12, align = "center" }, {
    ui.row({ gap = 14, align = "center", translateX = x }, cards),
    ui.row({ gap = 6, align = "center" }, dots),
  }))
end

draw = function()
  local n = #layouts
  cards = {
    card((index - 2) % n + 1, false),
    card(index, true),
    card(index % n + 1, false),
  }
  dots = {}
  for i = 1, n do
    table.insert(dots, ui.box({ width = i == index and 22 or 8, height = 8, radius = 4,
      fill = i == index and "primary" or "on_surface/0.3" }))
  end
  show(from)
end

local function stop()
  from = 0
  panel.setNeedsFrameTick(false)
end

function onFrameTick(delta)
  if from == 0 then return stop() end
  elapsed = elapsed + (tonumber(delta) or 16)
  frames = frames + 1
  local left = 1 - math.min(elapsed / DURATION, 1)
  if left <= 0 or frames >= 30 then -- always ends, even with odd timings
    stop()
    show(0)
    apply() -- change the real windows after the slide, not during it
  else
    show(math.floor(from * left * left * left)) -- ease out
  end
end

local function load()
  local base = noctalia.getenv("XDG_CONFIG_HOME") or "~/.config"
  path = base .. "/umbriel/modules/layout.toml"
  kept, from = false, 0
  original = noctalia.readFile(path)
  if not original then
    noctalia.notifyError("Layout Picker", "Cannot read " .. path)
    panel.close()
    return
  end
  layouts = parse("\n" .. original)
  if #layouts == 0 then
    noctalia.notifyError("Layout Picker", "No #@ lines found in layout.toml")
    original = nil
    panel.close()
    return
  end
  -- Start on the card that matches the most settings already in the file.
  local values, best = settings(original), 0
  index = 1
  for i, item in ipairs(layouts) do
    local matches, all = 0, not item.tabs
    for _, v in ipairs(item.set) do
      if values[v.section .. "." .. v.key] == v.value then matches = matches + 1
      else all = false end
    end
    if all and matches > best then index, best = i, matches end
  end
  draw()
end

-- Show errors on screen instead of an empty strip.
function onOpen()
  local ok, err = pcall(load)
  if not ok then
    noctalia.log(tostring(err))
    panel.render(ui.label({ text = "Layout Picker error: " .. tostring(err), maxWidth = 700, maxLines = 6 }))
  end
end

function onClose()
  stop()
  if original and not kept then noctalia.writeFile(path, original) end
  original = nil
end

function onKey(chord, pressed)
  if not pressed then return end
  local step = { Left = -1, Right = 1, Up = -1, Down = 1 }
  if step[chord] then select(index + step[chord])
  elseif chord == "Return" then keep()
  elseif tonumber(chord) and tonumber(chord) <= #layouts then select(tonumber(chord)) end
end
