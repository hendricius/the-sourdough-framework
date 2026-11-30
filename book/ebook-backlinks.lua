-- Adds a link back from every bibliography entry to the places that cite it.
--
-- Amazon flags the Kindle edition with "Footnotes not backlinked" otherwise.
-- tex4ht links the footnotes both ways (fn-in in tex4ebook.cfg), but a
-- citation like [29] only goes to the bibliography and there is no way back.
--
-- An entry that is cited once gets ↑, one that is cited several times gets
-- ↑ a b c, like on Wikipedia. The build fails if a footnote or citation is
-- left without a link back.
--
-- Usage: texlua ebook-backlinks.lua <unpacked ebook directory>

local oebps = assert(arg[1], "usage: texlua ebook-backlinks.lua <unpacked epub>")
  .. "/OEBPS/"

local function read(name)
  local f = assert(io.open(oebps .. name, "rb"))
  local s = f:read("*a")
  f:close()
  return s
end

local function write(name, s)
  local f = assert(io.open(oebps .. name, "wb"))
  f:write(s)
  f:close()
end

local function attr(tag, name)
  return tag:match("%s" .. name .. "=['\"]([^'\"]*)['\"]")
end

-- The pages in reading order, so a, b and c follow the book.
local opf = read("content.opf")
local manifest = {}
for tag in opf:gmatch("<item%s[^>]*>") do
  manifest[attr(tag, "id")] = attr(tag, "href")
end
local spine, pages, built = {}, {}, {}
for tag in opf:gmatch("<itemref%s[^>]*>") do
  local name = manifest[attr(tag, "idref")]
  if name and name:match("%.x?html$") and not pages[name] then
    spine[#spine + 1] = name
    pages[name] = read(name)
    built[name] = pages[name]
  end
end

-- Every citation gets an id to come back to.
local cited, sources, count = {}, {}, 0
for _, name in ipairs(spine) do
  pages[name] = pages[name]:gsub("<a%s[^>]*>", function(tag)
    local file, target = (attr(tag, "href") or ""):match("^([^#]*)#(cite%..+)$")
    if not target then return nil end
    count = count + 1
    local id = attr(tag, "id")
    if not id then
      id = "cite-ref-" .. count
      tag = tag:gsub(">$", " id='" .. id .. "'>")
    end
    if not cited[target] then
      cited[target] = { page = file ~= "" and file or name }
      sources[#sources + 1] = target
    end
    table.insert(cited[target], { page = name, id = id })
    return tag
  end)
end

-- Every bibliography entry ends with its way back.
local letters = "abcdefghijklmnopqrstuvwxyz"
for _, target in ipairs(sources) do
  local refs = cited[target]
  assert(#refs <= #letters, target .. " is cited more often than there are letters")
  local back = {}
  for i, ref in ipairs(refs) do
    local label = #refs == 1 and "↑" or letters:sub(i, i)
    back[i] = "<a href='" .. ref.page .. "#" .. ref.id .. "'>" .. label .. "</a>"
  end
  local page = assert(pages[refs.page], "the bibliography " .. refs.page .. " is not in the book")
  local at = page:find("id='" .. target .. "'", 1, true)
    or page:find('id="' .. target .. '"', 1, true)
  assert(at, "the bibliography has no entry " .. target)
  local stop = assert(page:find("</p>", at, true), "the entry " .. target .. " has no end")
  pages[refs.page] = page:sub(1, stop - 1)
    .. " " .. (#refs > 1 and "↑ " or "") .. table.concat(back, " ")
    .. page:sub(stop)
end

-- Every link into a footnote or the bibliography needs an id, and the note it
-- leads to needs a link back to that id.
local missing = 0
for _, name in ipairs(spine) do
  for tag in pages[name]:gmatch("<a%s[^>]*>") do
    local file, target = (attr(tag, "href") or ""):match("^([^#]*)#(.+)$")
    if target and (target:match("^fn%d+x%d+$") or target:match("^cite%.")) then
      local id = attr(tag, "id")
      local here = file == "" or file == name
      local note = pages[here and name or file]
      local back = id and note and (note:find("href='" .. name .. "#" .. id .. "'", 1, true)
        or here and note:find("href='#" .. id .. "'", 1, true))
      if not back then
        missing = missing + 1
        io.stderr:write(name, ": the link to ", target, " has no way back\n")
      end
    end
  end
end
if missing > 0 then
  io.stderr:write(missing, " notes in the ebook do not link back to the text\n")
  os.exit(1)
end

for _, name in ipairs(spine) do
  if pages[name] ~= built[name] then write(name, pages[name]) end
end
print(("ebook-backlinks: %d citations of %d sources link back to the text"):format(count, #sources))
