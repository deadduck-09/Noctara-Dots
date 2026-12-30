--!nonstrict
-- Fast offline picker for emoji, kaomoji and maths symbols, plus GIF search.
local ROOT = "/tmp/gifi"
local MEDIA, THUMBS = ROOT .. "/media", ROOT .. "/thumbs"
local PREVIEW = ROOT .. "/preview"
local TABS = { "Emoji", "Kamoji", "GIFs", "Maths Symbols" }
local DATA = { [1] = "data/emoji.tsv", [2] = "data/kaomoji.tsv", [4] = "data/maths.tsv" }
local COLS = { 8, 3, 3, 8 }
local PAGE, GIF_PAGE, PIN_MAX = 160, 9, 24
local MAX_MEDIA, MAX_THUMBS, CACHE_TTL = 5, 48, 600000
local LOAD_ROWS = 128
local PREVIEW_FRAMES, PREVIEW_MS = 24, 80

local query, tab, selected, opened = "", 1, 1, 0
local session = 0
local isOpen, status, busy, busySince = false, "", false, 0
local dueAt, deadline = nil, nil
local localData, localTab, loadState, shown, shownLimit, pinnedCount = nil, 0, nil, {}, PAGE, 0
local usage, sysCounts, sysRecent = { counts = {}, recent = {} }, {}, {}
local gifResults, gifShown, gifSeen, gifQueue, gifErrors = {}, {}, {}, {}, {}
local gifOffset, gifNextPos, gifGen, gifPending, gifThumbGen, gifActive = 0, nil, 0, 0, 0, 0
local gifQuery, gifResultsQuery, gifResultsAt = "", nil, 0
local previewGen, previewWanted, previewKey, previewIndex = 0, nil, nil, 0
local previewFrames, previewDueAt, previewNextAt = {}, nil, 0
local previewDir, previewJobActive, previewJobId = nil, false, 0

local render, activate_selected, gif_search, pump, use_gif, set_tab

local function cfg(k) return noctalia.getConfig(k) end
local function trim(s) return noctalia.string.trim(s or "") end
local function safe(s) return (string.gsub(tostring(s), "[^%w_-]", "")) end
local function magick()
  return if noctalia.commandExists("magick") then "magick" elseif noctalia.commandExists("convert") then "convert" else nil
end
local function mime_of(s)
  local ext = string.lower(string.match(s, "%.(%a+)%?") or string.match(s, "%.(%a+)$") or "")
  local m = ({ gif = "image/gif", png = "image/png", jpg = "image/jpeg", jpeg = "image/jpeg", webp = "image/webp" })[ext]
  return m, ext
end
local function cache_budgets()
  local total = math.max(1, tonumber(cfg("max_mb")) or 8) * 1048576
  local thumbs = math.min(2 * 1048576, math.floor(total * 0.25))
  return total, thumbs, math.max(0, total - thumbs)
end

-- Usage (most-used emojis). Local counts are merged with Noctalia's own Emoji tracker.
local function read_json(path)
  local raw = noctalia.readFile(path)
  if not raw then return nil end
  local ok, d = pcall(noctalia.json.decode, raw)
  return if ok and type(d) == "table" then d else nil
end

local function load_usage()
  usage = { counts = {}, recent = {} }
  sysCounts, sysRecent = {}, {}
  local dir = noctalia.pluginDataDir()
  if not dir then return end
  local d = read_json(dir .. "/usage.json")
  if d then
    if type(d.counts) == "table" then
      for k, v in pairs(d.counts) do if type(k) == "string" and type(v) == "number" and v > 0 then usage.counts[k] = v end end
    end
    if type(d.recent) == "table" then
      for _, k in ipairs(d.recent) do if type(k) == "string" then table.insert(usage.recent, k) end end
    end
  end
  local state = string.match(dir, "^(.*)/plugins/data/")
  if state then
    local uc = read_json(state .. "/usage_counts.json")
    if uc and type(uc.Emoji) == "table" then sysCounts = uc.Emoji end
    local ru = read_json(state .. "/recently_used.json")
    if ru and type(ru.Emoji) == "table" then sysRecent = ru.Emoji end
  end
end

local function save_usage()
  local dir = noctalia.pluginDataDir()
  if dir then
    noctalia.mkdirAll(dir)
    noctalia.writeFile(dir .. "/usage.json", noctalia.json.encode(usage))
  end
end

local function record_emoji(ch)
  usage.counts[ch] = (usage.counts[ch] or 0) + 1
  for i = #usage.recent, 1, -1 do if usage.recent[i] == ch then table.remove(usage.recent, i) end end
  table.insert(usage.recent, 1, ch)
  if #usage.recent > 60 then table.remove(usage.recent) end
  save_usage()
end

local function emoji_count(ch) return (usage.counts[ch] or 0) + (sysCounts["emoji-" .. ch] or 0) end

-- Local datasets: compact TSV, parsed a chunk per frame so no callback blows the host CPU budget.
local function load_step()
  local L = loadState
  if not L then return false end
  local raw, pos, len = L.raw, L.pos, #L.raw
  local v, n, h, ln, map, rows = L.v, L.n, L.h, L.ln, L.map, 0
  while pos <= len and rows < LOAD_ROWS do
    local nl = string.find(raw, "\n", pos, true)
    local e = if nl then nl - 1 else len
    if e >= pos then
      local line = string.sub(raw, pos, e)
      local t1 = string.find(line, "\t", 1, true)
      if t1 then
        local t2 = string.find(line, "\t", t1 + 1, true)
        if t2 then
          local a = string.sub(line, 1, t1 - 1)
          if a ~= "" then
            local i = #v + 1
            local b = string.sub(line, t1 + 1, t2 - 1)
            v[i], n[i], h[i], ln[i] = a, b, string.sub(line, t2 + 1), string.lower(b)
            if map then map[a] = i end
          end
        end
      end
    end
    pos = if nl then nl + 1 else len + 1
    rows += 1
  end
  L.pos = pos
  if pos <= len then return true end
  localData, localTab, loadState = { v = v, n = n, h = h, ln = ln, emojiIndex = map }, L.tab, nil
  return false
end

local function start_load(idx)
  loadState = { tab = idx, raw = noctalia.readFile(DATA[idx]) or "", pos = 1, v = {}, n = {}, h = {}, ln = {},
    map = if idx == 1 then {} else nil }
  localData, localTab = nil, 0
  if isOpen then panel.setNeedsFrameTick(true) end
  load_step()
end

local function avail_emoji_map()
  return if localData and localData.emojiIndex then localData.emojiIndex else nil
end

local function pinned_chars()
  local d = localData
  local map = avail_emoji_map()
  if not d or not map then return {} end
  local rank = {}
  for i, ch in ipairs(usage.recent) do if rank[ch] == nil then rank[ch] = i end end
  local off = #usage.recent + 1000
  for i, id in ipairs(sysRecent) do
    if type(id) == "string" then
      local ch = string.sub(id, 7)
      if rank[ch] == nil then rank[ch] = off + i end
    end
  end
  local cand = {}
  for ch, c in pairs(usage.counts) do if c > 0 and map[ch] then cand[ch] = true end end
  for id, c in pairs(sysCounts) do
    if type(id) == "string" and type(c) == "number" and c > 0 and string.sub(id, 1, 6) == "emoji-" then
      local ch = string.sub(id, 7)
      if map[ch] then cand[ch] = true end
    end
  end
  local list = {}
  for ch in pairs(cand) do list[#list + 1] = { ch = ch, c = emoji_count(ch), r = rank[ch] or 99999 } end
  table.sort(list, function(a, b)
    if a.c ~= b.c then return a.c > b.c end
    if a.r ~= b.r then return a.r < b.r end
    return a.ch < b.ch
  end)
  local out = {}
  for i = 1, math.min(#list, PIN_MAX) do out[i] = list[i].ch end
  return out
end

local function build_local(q)
  local d = localData
  shown, pinnedCount = {}, 0
  if not d then return end
  local rawq = trim(q)
  local low = string.lower(rawq)
  local terms = {}
  for w in string.gmatch(low, "%S+") do terms[#terms + 1] = w end
  local emojiMap = if tab == 1 then avail_emoji_map() else nil
  if emojiMap and rawq ~= "" and emojiMap[rawq] then shown[1] = emojiMap[rawq]; return end
  if #terms == 0 then
    if emojiMap then
      local pins = pinned_chars()
      pinnedCount = #pins
      local skip = {}
      for i = 1, #pins do
        local idx = emojiMap[pins[i]]
        if idx then skip[pins[i]] = true; shown[#shown + 1] = idx end
      end
      for i = 1, #d.v do if not skip[d.v[i]] then shown[#shown + 1] = i end end
    else
      for i = 1, #d.v do shown[i] = i end
    end
    return
  end
  -- Bucket by integer score (descending keys, insertion order within a bucket keeps index tie-break).
  local buckets, keys, isEmoji = {}, {}, emojiMap ~= nil
  local nt = #terms
  for i = 1, #d.v do
    local exact = d.v[i] == rawq
    local ok = exact
    local h = d.h[i]
    if not ok then
      ok = true
      for j = 1, nt do
        if not string.find(h, terms[j], 1, true) then ok = false; break end
      end
    end
    if ok then
      local sc
      local ln = d.ln[i]
      if exact then sc = 2000
      elseif ln == low then sc = 1000
      elseif string.sub(ln, 1, #low) == low then sc = 500
      elseif string.find(ln, low, 1, true) then sc = 250
      else sc = math.max(10, 160 - (string.find(h, terms[1], 1, true) or 1)) end
      if isEmoji then
        local c = emoji_count(d.v[i])
        if c > 0 then sc += math.min(c * 8, 120) end
      end
      local b = buckets[sc]
      if not b then b = {}; buckets[sc] = b; keys[#keys + 1] = sc end
      b[#b + 1] = i
    end
  end
  table.sort(keys, function(a, b) return a > b end)
  local k = 0
  for _, sc in ipairs(keys) do
    local b = buckets[sc]
    for j = 1, #b do k += 1; shown[k] = b[j] end
  end
end

-- Clipboard + auto-paste.
local function queue_paste()
  if cfg("auto_paste") == false then return end
  if noctalia.commandExists("wtype") then
    noctalia.runAsync({ "sh", "-c", "sleep 0.35; wtype -M ctrl -k v -m ctrl" })
  else
    noctalia.notify("Gifi", "Copied. Install wtype for automatic paste.")
  end
end

local function deliver(label)
  status = label
  queue_paste()
  panel.close()
end

local function activate_local(paste)
  local d = localData
  local idx = if d then shown[selected] else nil
  if not d then status = if loadState then "Loading…" else "No data"; render(); return end
  if not idx then status = "Nothing selected"; render(); return end
  local text = d.v[idx]
  if not noctalia.copyToClipboard(text, "text/plain") then status = "Copy failed"; render(); return end
  if tab == 1 then record_emoji(text) end
  if paste then deliver("Copied " .. text) else status = "Copied " .. text; render() end
end

-- Cache pruning: media <= 5 files and budgets strictly bound both folders.
local function clean_parts(dir)
  for _, name in ipairs(noctalia.listDir(dir) or {}) do
    if string.sub(name, -5) == ".part" then noctalia.removeFile(dir .. "/" .. name) end
  end
end

local function list_files(dir, accept)
  local out = {}
  for _, name in ipairs(noctalia.listDir(dir) or {}) do
    if string.sub(name, -5) ~= ".part" then
      local p = dir .. "/" .. name
      local info = noctalia.fileInfo(p)
      if info and not info.isDir then
        if accept and not accept(name) then
          noctalia.removeFile(p)
        else
          out[#out + 1] = { p = p, m = info.mtime, s = info.size }
        end
      end
    end
  end
  table.sort(out, function(a, b)
    if a.m ~= b.m then return a.m > b.m end
    return a.p < b.p
  end)
  return out
end

local function prune_media()
  local _, _, media_budget = cache_budgets()
  local files = list_files(MEDIA, function(name) return string.sub(name, 1, 5) == "gifi_" end)
  local total = 0
  for i, f in ipairs(files) do
    if i > MAX_MEDIA then
      noctalia.removeFile(f.p)
    else
      total += f.s
    end
  end
  if total > media_budget then
    for i = math.min(#files, MAX_MEDIA), 1, -1 do
      if total <= media_budget then break end
      local f = files[i]
      if noctalia.removeFile(f.p) then total -= f.s end
    end
  end
end

local function prune_thumbs()
  local _, thumb_budget = cache_budgets()
  local files = list_files(THUMBS, function(name)
    return string.sub(name, 1, 6) == "GIPHY_" or string.sub(name, 1, 6) == "KLIPY_"
  end)
  local total = 0
  for i, f in ipairs(files) do
    if i > MAX_THUMBS or total + f.s > thumb_budget then
      noctalia.removeFile(f.p)
    else
      total += f.s
    end
  end
end

local function clean_root()
  for _, name in ipairs(noctalia.listDir(ROOT) or {}) do
    if name ~= "media" and name ~= "thumbs" then
      local p = ROOT .. "/" .. name
      local info = noctalia.fileInfo(p)
      if info and info.isDir then
        noctalia.runAsync({ "rm", "-rf", "--", p })
      else
        noctalia.removeFile(p)
      end
    end
  end
end

-- GIF thumbnails.
pump = function()
  if not isOpen or tab ~= 3 then return end
  local my = gifThumbGen
  while gifActive < 4 and #gifQueue > 0 do
    local it = table.remove(gifQueue, 1)
    local path = THUMBS .. "/" .. it.key .. ".png"
    if noctalia.fileExists(path) then
      it.path = path
    else
      gifActive += 1
      local part = THUMBS .. "/" .. it.key .. "." .. my .. ".part"
      noctalia.removeFile(part)
      local function finish(file)
        if my ~= gifThumbGen then return end
        gifActive = math.max(0, gifActive - 1)
        if file then
          it.path = file
          prune_thumbs()
        else
          it.thumbFailed = true
        end
        if isOpen and tab == 3 then render(); pump() end
      end
      local started = noctalia.download(it.thumb, part, function(ok)
        if my ~= gifThumbGen then noctalia.removeFile(part); return end
        if not ok then noctalia.removeFile(part); finish(nil); return end
        local im = magick()
        if im then
          local okr = noctalia.runAsync({ im, part .. "[0]", "-resize", "360x270>", "PNG32:" .. path }, function(r)
            noctalia.removeFile(part)
            if my ~= gifThumbGen then return end
            finish(if r.exitCode == 0 then path else nil)
          end, 10000)
          if not okr then noctalia.removeFile(part); finish(nil) end
        else
          local ext = string.lower(string.match(it.thumb, "%.(%a+)%?") or string.match(it.thumb, "%.(%a+)$") or "img")
          local raw = THUMBS .. "/" .. it.key .. "." .. ext
          noctalia.removeFile(raw)
          local file = if noctalia.renameFile(part, raw) then raw else nil
          if not file then noctalia.removeFile(part) end
          finish(file)
        end
      end)
      if not started then
        gifActive = math.max(0, gifActive - 1)
        it.thumbFailed = true
      end
    end
  end
end

-- GIF providers.
local function gif_score(it, terms, q)
  local pos = math.max(0, 1 - it.pos / 60)
  if q == "" then return (if it.trending then 2 else 0) + pos end
  local title = string.lower(it.title)
  local rel = 0
  for _, t in ipairs(terms) do if string.find(title, t, 1, true) then rel = 1; break end end
  return 3 * rel + pos + (if it.trending then 0.4 else 0) + (it.pop or 0) * 0.2
end

local function gif_add(it, terms, q)
  if not (it.url and it.thumb) or gifSeen[it.url] then return end
  gifSeen[it.url] = true
  it.key = safe(it.source .. "_" .. tostring(it.id))
  if it.key == "" then it.key = safe(it.source) .. "_" .. it.pos end
  it.score = gif_score(it, terms, q)
  gifResults[#gifResults + 1] = it
  gifQueue[#gifQueue + 1] = it
end

local function gif_request(name, url, terms, q, handle)
  local mine = gifGen
  gifPending += 1
  local ok = noctalia.http({ url = url, headers = { "Accept: application/json" } }, function(res)
    if mine ~= gifGen then return end
    gifPending -= 1
    local d = nil
    if res.ok and res.status == 200 then
      local okd, parsed = pcall(noctalia.json.decode, res.body)
      if okd and type(parsed) == "table" then d = parsed end
    end
    if d then
      gifErrors[name] = nil
      handle(d)
      table.sort(gifResults, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return a.pos < b.pos
      end)
      gifShown = gifResults
      pump()
    else
      gifErrors[name] = if res.status == 429 then "rate limited"
        elseif res.status == 401 or res.status == 403 then "check API key"
        else "unavailable"
    end
    if gifPending == 0 then
      deadline = nil
      if gifQuery == "" and #gifResults > 0 then gifResultsQuery, gifResultsAt = "", noctalia.nowMs() end
      if status == "Loading more…" then status = "" end
      if isOpen then panel.setNeedsFrameTick(dueAt ~= nil) end
    end
    render()
  end)
  if not ok then
    gifPending -= 1
    gifErrors[name] = "could not start"
  end
end

local function giphy(q, terms)
  local key = cfg("giphy_key")
  if not key or key == "" then return end
  local path = if q == "" then "trending?" else "search?q=" .. noctalia.string.urlEncode(q) .. "&"
  gif_request("GIPHY", "https://api.giphy.com/v1/gifs/" .. path .. "api_key=" .. noctalia.string.urlEncode(key)
    .. "&limit=" .. GIF_PAGE .. "&offset=" .. gifOffset .. "&rating=pg-13", terms, q, function(d)
    for i, g in ipairs(d.data or {}) do
      local im = g.images or {}
      local trend = g.trending_datetime
      local trending = q == "" or (trend ~= nil and trend ~= "" and string.sub(trend, 1, 4) ~= "0000")
      gif_add({
        source = "GIPHY", id = g.id, title = g.title or "", pos = gifOffset + i,
        trending = trending, pop = if trending then 1 else 0,
        url = (im.downsized or im.fixed_height or im.original or {}).url,
        small = (im.fixed_width or im.downsized_small or im.original or {}).url,
        thumb = (im.fixed_width_still or im.fixed_width or im.original or {}).url,
      }, terms, q)
    end
  end)
end

local function klipy(q, terms)
  local key = cfg("klipy_key")
  if not key or key == "" then return end
  local page = if gifNextPos then "&pos=" .. noctalia.string.urlEncode(gifNextPos) else ""
  local path = if q == "" then "featured?" else "search?q=" .. noctalia.string.urlEncode(q) .. "&"
  gif_request("KLIPY", "https://api.klipy.com/v2/" .. path .. "key=" .. noctalia.string.urlEncode(key)
    .. "&limit=" .. GIF_PAGE .. "&contentfilter=medium" .. page, terms, q, function(d)
    gifNextPos = if d.next and d.next ~= "" then tostring(d.next) else nil
    for i, g in ipairs(d.results or {}) do
      local f = g.media_formats or {}
      local still = f.tinygifpreview or f.nanogifpreview or f.gifpreview or f.tinygif or f.nanogif or {}
      gif_add({
        source = "KLIPY", id = g.id, title = g.content_description or g.title or "", pos = gifOffset + i,
        trending = q == "", pop = 0,
        url = (f.gif or f.mediumgif or f.tinygif or f.nanogif or {}).url,
        small = (f.tinygif or f.nanogif or f.tinywebp or f.nanowebp or {}).url,
        thumb = still.url,
      }, terms, q)
    end
  end)
end

gif_search = function(more)
  if more then
    local has_giphy = cfg("giphy_key") ~= nil and cfg("giphy_key") ~= ""
    local has_klipy_more = cfg("klipy_key") ~= nil and cfg("klipy_key") ~= "" and gifNextPos ~= nil
    if gifPending > 0 or #gifResults == 0 or (not has_giphy and not has_klipy_more) then return end
    gifOffset += GIF_PAGE
    status = "Loading more…"
    dueAt = nil
  else
    dueAt, deadline = nil, nil
    gifGen += 1
    gifOffset, gifNextPos, gifPending = 0, nil, 0
    gifResults, gifShown, gifSeen, gifQueue, gifErrors = {}, {}, {}, {}, {}
    gifThumbGen += 1
    gifActive = 0
    gifResultsAt, gifResultsQuery = 0, nil
    selected, status, busy = 1, "", false
  end
  local q = string.lower(trim(query))
  local terms = {}
  for w in string.gmatch(q, "%S+") do terms[#terms + 1] = w end
  gifQuery = q
  deadline = noctalia.nowMs() + 8000
  local any = false
  if cfg("giphy_key") ~= nil and cfg("giphy_key") ~= "" then any = true; giphy(q, terms) end
  if cfg("klipy_key") ~= nil and cfg("klipy_key") ~= "" and (not more or gifNextPos ~= nil) then any = true; klipy(q, terms) end
  if not any then
    deadline = nil
    if not more then status = "Add a GIPHY or KLIPY key for GIFs" end
  elseif gifPending == 0 then
    deadline = nil
  end
  if isOpen then
    panel.setNeedsFrameTick(deadline ~= nil or dueAt ~= nil)
    render()
  end
end

-- GIF download/copy.
local function fetch(it, mySession, done)
  local _, _, cap = cache_budgets()
  local urls = {}
  if it.url then urls[#urls + 1] = it.url end
  if it.small and it.small ~= it.url then urls[#urls + 1] = it.small end
  local why = "no usable link"
  local function attempt(n)
    local url = urls[n]
    if not url then done(nil, nil, why); return end
    local mime, ext = mime_of(url)
    if not mime or ext == "" then why = "unsupported format"; attempt(n + 1); return end
    local path = MEDIA .. "/gifi_" .. it.key .. "." .. ext
    if noctalia.fileExists(path) then
      local info = noctalia.fileInfo(path)
      if info and info.size > 0 and info.size <= cap then done(path, mime); return end
      noctalia.removeFile(path)
    end
    local part = path .. "." .. mySession .. ".part"
    noctalia.removeFile(part)
    local settled = false
    local function finish(ok, reason)
      if settled then return end
      settled = true
      if mySession ~= session then noctalia.removeFile(part); return end
      local info = if ok then noctalia.fileInfo(part) else nil
      if info and info.size > 0 and info.size <= cap and noctalia.renameFile(part, path) then
        prune_media()
        done(path, mime)
        return
      end
      noctalia.removeFile(part)
      if reason then why = reason end
      attempt(n + 1)
    end
    local started = noctalia.runAsync({ "curl", "-fsSL", "--retry", "2", "--connect-timeout", "8", "--max-time", "20",
      "--max-filesize", tostring(cap), "-o", part, url }, function(r)
      if r.exitCode == 0 then finish(true)
      else finish(false, if r.timedOut then "timed out" elseif r.exitCode == 63 then "file too large" else "curl error " .. tostring(r.exitCode)) end
    end, 60000)
    if not started then
      local dl = noctalia.download(url, part, function(ok) finish(ok, if ok then nil else "download failed") end)
      if not dl then why = "download did not start"; attempt(n + 1) end
    end
  end
  attempt(1)
end

local function copy_still(path, mime, mySession)
  local function finish(data)
    busy = false
    if mySession ~= session or not isOpen then return end
    if not data then status = "Still conversion failed"; render(); return end
    if not noctalia.copyToClipboard(data, "image/png") then status = "Clipboard failed"; render(); return end
    status = "Copied still image"
    render()
  end
  if mime == "image/png" then finish(noctalia.readFile(path)); return end
  local im = magick()
  if not im then busy = false; status = "Install imagemagick for stills"; render(); return end
  local still = ROOT .. "/still_" .. mySession .. ".png"
  noctalia.mkdirAll(ROOT)
  noctalia.removeFile(still)
  local started = noctalia.runAsync({ im, path .. "[0]", "-resize", "480x360>", "PNG32:" .. still }, function(r)
    local data = if r.exitCode == 0 then noctalia.readFile(still) else nil
    noctalia.removeFile(still)
    if mySession == session and isOpen then finish(data) else busy = false end
  end, 10000)
  if not started then noctalia.removeFile(still); busy = false; status = "Still conversion did not start"; render() end
end

use_gif = function(mode)
  local it = gifShown[selected]
  if not it then status = "Nothing selected"; render(); return end
  if mode == "link" then
    status = if noctalia.copyToClipboard(it.url, "text/plain") then "Link copied" else "Link copy failed"
    render()
    return
  end
  local now = noctalia.nowMs()
  if busy and now - busySince < 40000 then status = "Still working on the last one…"; render(); return end
  local mySession = session
  busy, busySince, status = true, now, "Downloading…"
  render()
  fetch(it, mySession, function(path, mime, why)
    if not isOpen or mySession ~= session then busy = false; return end
    if not path then
      busy = false
      noctalia.copyToClipboard(it.url, "text/plain")
      status = "Download failed (" .. tostring(why) .. "). Link copied."
      render()
      return
    end
    if mode == "save" then
      local dir = noctalia.expandPath("~/Pictures/Gifi")
      noctalia.mkdirAll(dir)
      local name = string.match(path, "[^/]+$")
      local started = noctalia.runAsync({ "cp", "--", path, dir .. "/" .. name }, function(r)
        busy, status = false, if r.exitCode == 0 then "Saved to ~/Pictures/Gifi" else "Save failed"
        if isOpen then render() end
      end, 10000)
      if not started then busy, status = false, "Save failed"; render() end
      return
    end
    if mode == "show" then
      busy, status = false, "File: " .. path
      noctalia.revealPath(path)
      panel.close()
      return
    end
    if mode == "still" then copy_still(path, mime, mySession); return end
    local ok
    if mime == "image/gif" and cfg("gif_as_file") ~= false then
      ok = noctalia.copyToClipboard("file://" .. path .. "\r\n", "text/uri-list")
    else
      local data = noctalia.readFile(path)
      ok = data ~= nil and noctalia.copyToClipboard(data, mime)
    end
    busy = false
    if not ok then status = "Clipboard failed"; render(); return end
    if mode == "paste" then deliver("Copied GIF") else status = "Copied GIF"; render() end
  end)
end

activate_selected = function(mode)
  if tab == 3 then
    use_gif(mode)
  elseif mode == "copy" then
    activate_local(false)
  else
    activate_local(true)
  end
end

-- Tab / panel lifecycle.
local function cancel_gif()
  local wasPending = gifPending > 0
  dueAt, deadline = nil, nil
  gifGen += 1
  gifPending, gifQueue = 0, {}
  gifThumbGen += 1
  gifActive = 0
  if wasPending or gifResultsQuery ~= "" or gifResultsAt == 0 then
    gifResults, gifShown, gifResultsAt, gifResultsQuery = {}, {}, 0, nil
  end
end

local function show_gif_tab()
  if query == "" and gifResultsQuery == "" and gifResultsAt > 0 and #gifResults > 0
    and noctalia.nowMs() - gifResultsAt < CACHE_TTL and gifPending == 0 then
    gifShown = gifResults
    gifQueue = {}
    for _, it in ipairs(gifResults) do
      if it.path and not noctalia.fileExists(it.path) then it.path = nil end
      if not it.path then it.thumbFailed = nil; gifQueue[#gifQueue + 1] = it end
    end
    gifThumbGen += 1
    gifActive = 0
    pump()
    render()
  else
    gif_search(false)
  end
end

local function enter_tab(idx)
  tab = idx
  selected, shownLimit, status, busy = 1, PAGE, "", false
  dueAt, deadline = nil, nil
  if idx == 3 then
    localData, localTab, loadState, shown, pinnedCount = nil, 0, nil, {}, 0
    show_gif_tab()
  else
    shown, pinnedCount = {}, 0
    start_load(idx)
    build_local(query)
    render()
  end
end

set_tab = function(idx)
  if idx == tab then return end
  if tab == 3 then cancel_gif() end
  enter_tab(idx)
end

local function placeholder()
  if tab == 3 then return "Search GIFs…"
  elseif tab == 2 then return "Search kaomoji…"
  elseif tab == 4 then return "Search maths symbols…"
  else return "Search emojis…" end
end

local function help_text()
  if tab == 3 then return "Enter Paste · ^C Copy · ^S Still · ^Return Save · ^O File · ^L Link · Tab"
  else return "Enter Paste · ^C Copy · Arrows Move · Tab Switch · Esc Close" end
end

local function reveal_key_for(total, pin)
  if total <= 0 then return nil end
  local pos = math.clamp(selected, 1, total)
  local cols = COLS[tab]
  local start
  if pin > 0 and pos > pin then start = pin + ((pos - pin - 1) // cols) * cols + 1
  else start = ((pos - 1) // cols) * cols + 1 end
  return "r" .. start
end

local function local_cell(pos, d, idx)
  local on = pos == selected
  local v, n = d.v[idx], d.n[idx]
  local w, h, fs = 68, 52, 28
  if tab == 2 then w, h, fs = 188, 48, 14 elseif tab == 4 then w, h, fs = 68, 50, 24 end
  return ui.column({
    key = "e" .. idx, width = w, height = h, padding = 2, radius = 0, align = "center", justify = "center",
    fill = if on then "primary/0.25" else "surface_variant/0.3",
    border = if on then "primary" else "outline/0.15", borderWidth = if on then 2 else 1,
    tooltip = if n ~= "" then n else nil,
    onClick = function() selected = pos; activate_selected("paste") end,
  }, { ui.label({ text = v, fontSize = fs, maxLines = 1, textAlign = "center" }) })
end

local function gif_cell(pos, it)
  local on = pos == selected
  local content
  local frame = if on and previewKey == it.key and previewIndex > 0
    then (previewFrames[previewIndex] or previewFrames[1]) else nil
  local shown = frame or it.path
  if shown then
    content = ui.image({ path = shown, width = 176, height = 128, fit = "contain", radius = 4 })
  elseif it.thumbFailed then
    content = ui.column({ width = 176, height = 128, align = "center", justify = "center" }, { ui.glyph({ name = "photo-off", size = 22 }) })
  else
    content = ui.column({ width = 176, height = 128, align = "center", justify = "center" }, { ui.glyph({ name = "loader", size = 22 }) })
  end
  local tip = if shown or it.thumbFailed then (if it.title ~= "" then it.title else "GIF") else "Loading preview"
  return ui.column({
    key = "g" .. it.key, width = 184, height = 136, padding = 3, radius = 8,
    fill = if on then "primary/0.25" else "surface_variant/0.3",
    border = if on then "primary" else "outline/0.15", borderWidth = if on then 2 else 1,
    tooltip = tip,
    onClick = function() selected = pos; activate_selected("paste") end,
  }, { content })
end

-- Selected GIF live preview: download the small animated GIF, split up to 24 frames, cycle only the selected cell.
local function preview_sync()
  local it = if isOpen and tab == 3 then gifShown[selected] else nil
  local key = if it then it.key else nil
  if key == previewWanted then return end
  previewWanted = key
  previewGen += 1
  previewFrames, previewIndex, previewKey = {}, 0, nil
  previewNextAt, previewDueAt = 0, nil
  if previewDir then
    local old = previewDir
    previewDir = nil
    noctalia.runAsync({ "rm", "-rf", "--", old })
  end
  if key then
    previewDueAt = noctalia.nowMs() + 180
    if isOpen then panel.setNeedsFrameTick(true) end
  end
end

local function preview_clear()
  previewGen += 1
  previewWanted, previewKey, previewDir = nil, nil, nil
  previewFrames, previewIndex, previewDueAt, previewNextAt = {}, 0, nil, 0
  previewJobActive, previewJobId = false, 0
  noctalia.runAsync({ "rm", "-rf", "--", PREVIEW })
end

local function start_preview(it)
  if previewJobActive or not it then return end
  local url = it.small or it.url
  if not url or url == "" then return end
  local id = previewGen
  local dir = PREVIEW .. "/p" .. id
  previewJobActive, previewJobId = true, id
  previewDueAt = nil
  noctalia.mkdirAll(dir)
  local src = dir .. "/src"
  local pattern = dir .. "/f_%04d.png"
  local finished = false
  local function done(ok)
    if finished then return end
    finished = true
    if previewJobId == id then previewJobActive = false end
    local stale = id ~= previewGen or not isOpen or tab ~= 3
    if ok and not stale then
      local frames = {}
      for _, name in ipairs(noctalia.listDir(dir) or {}) do
        if string.sub(name, 1, 2) == "f_" and string.sub(name, -4) == ".png" then
          frames[#frames + 1] = dir .. "/" .. name
        end
      end
      table.sort(frames)
      noctalia.removeFile(src)
      if #frames > 0 then
        local old = previewDir
        previewDir, previewFrames, previewIndex, previewKey = dir, frames, 1, it.key
        previewNextAt = noctalia.nowMs() + PREVIEW_MS
        if old and old ~= dir then noctalia.runAsync({ "rm", "-rf", "--", old }) end
        if isOpen and tab == 3 then
          panel.setNeedsFrameTick(#frames > 1)
          render()
        end
        return
      end
    end
    noctalia.runAsync({ "rm", "-rf", "--", dir })
    if isOpen and tab == 3 and stale and previewDueAt ~= nil then panel.setNeedsFrameTick(true) end
  end
  local started = noctalia.runAsync({ "curl", "-fsSL", "--retry", "1", "--connect-timeout", "6", "--max-time", "20",
    "--max-filesize", tostring(8 * 1048576), "-o", src, url }, function(r)
    if r.exitCode ~= 0 then done(false); return end
    if id ~= previewGen or not isOpen or tab ~= 3 then noctalia.removeFile(src); done(false); return end
    local im = magick()
    if not im then done(false); return end
    local ok = noctalia.runAsync({ im, src .. "[0-" .. (PREVIEW_FRAMES - 1) .. "]", "-coalesce", "-resize", "176x128>",
      "PNG8:" .. pattern }, function(r2)
      noctalia.removeFile(src)
      done(r2.exitCode == 0)
    end, 20000)
    if not ok then done(false) end
  end, 30000)
  if not started then done(false) end
end

render = function()
  if not isOpen then return end
  preview_sync()
  local rows, total, count, pin = {}, 0, 0, 0
  if tab == 3 then
    total = #gifShown
    count = total
    for i = 1, count, 3 do
      local cells = {}
      for j = i, math.min(i + 2, count) do cells[#cells + 1] = gif_cell(j, gifShown[j]) end
      rows[#rows + 1] = ui.row({ key = "r" .. i, gap = 8 }, cells)
    end
    if count == 0 then
      local text = if gifPending > 0 then "Searching…" elseif status == "" then "No results" else nil
      if text then rows[#rows + 1] = ui.label({ text = text }) end
    elseif gifPending > 0 then
      rows[#rows + 1] = ui.label({ text = "Searching…", fontSize = 11 })
    end
  else
    local d = localData
    total = #shown
    count = math.min(total, shownLimit)
    if d then
      local cols = COLS[tab]
      pin = if tab == 1 and trim(query) == "" then math.min(pinnedCount, count) else 0
      local function add_rows(from, to)
        local pos = from
        while pos <= to do
          local cells = {}
          local start = pos
          local last = math.min(pos + cols - 1, to)
          for j = pos, last do cells[#cells + 1] = local_cell(j, d, shown[j]) end
          rows[#rows + 1] = ui.row({ key = "r" .. start, gap = if tab == 1 or tab == 4 then 6 else 8 }, cells)
          pos = last + 1
        end
      end
      if pin > 0 then
        rows[#rows + 1] = ui.label({ text = "Frequently used", fontSize = 12, fontWeight = "bold" })
        add_rows(1, pin)
        if count > pin then
          rows[#rows + 1] = ui.label({ text = "All emojis", fontSize = 12 })
          add_rows(pin + 1, count)
        end
      else
        add_rows(1, count)
      end
      if count == 0 then rows[#rows + 1] = ui.label({ text = "No matches" }) end
      if total > count then
        rows[#rows + 1] = ui.button({ text = "Show more (" .. (total - count) .. ")", variant = "ghost",
          onClick = function() shownLimit += PAGE; render() end })
      end
    elseif loadState then
      rows[#rows + 1] = ui.label({ text = "Loading " .. string.lower(TABS[tab]) .. "…" })
    end
  end
  local notes = {}
  for name in pairs(gifErrors) do notes[#notes + 1] = name end
  table.sort(notes)
  for i = 1, #notes do notes[i] = notes[i] .. ": " .. gifErrors[notes[i]] end
  local foot = if status ~= "" then status elseif loadState then "Loading…"
    elseif #notes > 0 then table.concat(notes, " · ") else help_text()
  local rk = if total > 0 then reveal_key_for(total, pin) else nil
  panel.render(ui.column({ gap = 8, padding = 12, flexGrow = 1 }, {
    ui.input({ key = "q" .. opened, value = query, placeholder = placeholder(), focus = true,
      onChange = function(v)
        query, status = v or "", ""
        if tab == 3 then
          gifGen += 1
          gifPending, deadline = 0, nil
          dueAt = noctalia.nowMs() + math.clamp(tonumber(cfg("debounce")) or 180, 50, 5000)
          panel.setNeedsFrameTick(true)
        else
          selected, shownLimit = 1, PAGE
          build_local(query)
          render()
        end
      end }),
    ui.segmented({ options = TABS, selectedIndex = tab - 1,
      onChange = function(_, value)
        local idx = table.find(TABS, value)
        if idx then set_tab(idx) end
      end }),
    ui.row({ flexGrow = 1, clip = true }, {
      ui.column({ width = 600 }, {
        ui.scroll({ flexGrow = 1, gap = if tab == 1 or tab == 4 then 6 else 8, revealKey = rk }, rows),
      }),
    }),
  }))
end

function onOpen()
  session += 1
  isOpen, opened, query, status, busy = true, opened + 1, "", "", false
  busySince, dueAt, deadline = 0, nil, nil
  noctalia.mkdirAll(ROOT)
  noctalia.mkdirAll(MEDIA)
  noctalia.mkdirAll(THUMBS)
  clean_root()
  preview_clear()
  clean_parts(MEDIA)
  clean_parts(THUMBS)
  prune_media()
  prune_thumbs()
  load_usage()
  local map = { Emoji = 1, Kamoji = 2, GIFs = 3, ["Maths Symbols"] = 4, Maths = 4, All = 1, Images = 1 }
  local idx = map[tostring(cfg("category") or "Emoji")] or 1
  localData, localTab, loadState, shown, pinnedCount = nil, 0, nil, {}, 0
  enter_tab(idx)
end

function onClose()
  session += 1
  isOpen = false
  local wasGif = tab == 3
  if wasGif then cancel_gif() end
  dueAt, deadline, busy = nil, nil, false
  localData, localTab, loadState, shown, pinnedCount = nil, 0, nil, {}, 0
  gifGen += 1
  gifThumbGen += 1
  gifPending, gifQueue, gifActive = 0, {}, 0
  gifResults, gifShown, gifSeen, gifErrors = {}, {}, {}, {}
  gifResultsAt, gifResultsQuery, gifQuery = 0, nil, ""
  preview_clear()
  panel.setNeedsFrameTick(false)
end

function onFrameTick()
  if not isOpen then return end
  if loadState then
    if load_step() then panel.setNeedsFrameTick(true); return end
    if status == "Loading…" then status = "" end
    build_local(query)
    if localTab == tab then render() end
  end
  local now = noctalia.nowMs()
  if dueAt and now >= dueAt and tab == 3 then
    gif_search(false)
    return
  end
  if tab == 3 and gifPending > 0 and deadline and now > deadline then
    gifGen += 1
    gifPending, deadline = 0, nil
    gifErrors.Network = "timed out"
    render()
  end
  local animating = false
  if tab == 3 then
    if previewDueAt and now >= previewDueAt then
      local it = gifShown[selected]
      if it and it.key == previewWanted then
        if not previewJobActive then start_preview(it) end
      else
        previewDueAt = nil
      end
    end
    local cur = gifShown[selected]
    if cur and previewKey == cur.key and #previewFrames > 1 then
      if now >= previewNextAt then
        previewIndex = (previewIndex % #previewFrames) + 1
        previewNextAt = now + PREVIEW_MS
        render()
      end
      animating = true
    end
  end
  panel.setNeedsFrameTick(loadState ~= nil or (tab == 3 and (dueAt ~= nil or (gifPending > 0 and deadline ~= nil)
    or previewDueAt ~= nil or animating)))
end

function onKey(chord, pressed, repeated)
  if not pressed then return end
  local nav = chord == "Up" or chord == "Down" or chord == "Left" or chord == "Right" or chord == "Home" or chord == "End"
  if repeated and not nav then return end
  if chord == "Return" then
    if tab == 3 and dueAt then gif_search(false) else activate_selected("paste") end
    return
  elseif chord == "ctrl+c" then activate_selected("copy"); return
  elseif chord == "ctrl+r" then
    if tab == 3 then gif_search(false) else build_local(query); render() end
    return
  elseif chord == "ctrl+s" then if tab == 3 then use_gif("still") end; return
  elseif chord == "ctrl+Return" then if tab == 3 then use_gif("save") end; return
  elseif chord == "ctrl+o" then if tab == 3 then use_gif("show") end; return
  elseif chord == "ctrl+l" then if tab == 3 then use_gif("link") end; return
  elseif chord == "Tab" then set_tab(tab % #TABS + 1); return
  end
  local cols = COLS[tab]
  local total = if tab == 3 then #gifShown else math.min(#shown, shownLimit)
  if total <= 0 then render(); return end
  if chord == "Home" then selected = 1
  elseif chord == "End" then selected = total
  elseif chord == "Down" then
    local nxt = selected + cols
    if nxt > total and tab == 3 then
      gif_search(true)
      return
    elseif nxt > total and #shown > total then
      shownLimit += PAGE
      total = math.min(#shown, shownLimit)
      selected = math.min(nxt, total)
    else
      selected = math.min(nxt, total)
    end
  elseif chord == "Up" then selected = math.max(1, selected - cols)
  elseif chord == "Left" then selected = math.max(1, selected - 1)
  elseif chord == "Right" then selected = math.min(total, selected + 1) end
  status = ""
  render()
end
