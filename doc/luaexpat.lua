-- Pandoc filter for luaexpat.html. It gives the headings of functions and
-- callbacks short ids and compares the page with the sources in src/. A dead
-- link, something undocumented and the documentation of something that does not
-- exist are errors and stop the build.

local stringify = pandoc.utils.stringify

local function fail (...)
   error("luaexpat docs: " .. string.format(...), 0)
end

local function readFile (name)
   local file = assert(io.open(name, "r"))
   local text = file:read("a")
   file:close()
   return text
end

-- "lxp.new(callbacks ...)" gets the id "lxp.new", "lxp.lom" the id "lxp.lom"
local function setId (header)
   local text = stringify(header)
   header.identifier = text:match("^([%w_.:]+)%(") or text:match("^lxp[%w.]*$")
                       or header.identifier
   return header
end

local function checkLinks (doc)
   local ids = {}
   doc:walk({
      Header = function (header)
         if ids[header.identifier] then
            fail("two headings with the id %s", header.identifier)
         end
         ids[header.identifier] = true
      end
   })
   doc:walk({
      Link = function (link)
         local id = link.target:match("^#(.+)$")
         if id and not ids[id] then
            fail("no heading for the link #%s", id)
         end
      end
   })
   return ids
end

-- All results of the pattern in a part of a source file, as keys of a table
local function namesIn (file, part, pattern)
   local text = readFile(file):match(part)
   if not text then
      fail("%s has changed, nothing found for %s", file, part)
   end
   local names = {}
   for name in text:gmatch(pattern) do
      names[name] = true
   end
   if not next(names) then
      fail("%s has changed, no names found with %s", file, pattern)
   end
   return names
end

local function compare (what, documented, exists)
   for name in pairs(exists) do
      if not documented[name] then
         fail("%s %s is not documented", what, name)
      end
   end
   for name in pairs(documented) do
      if not exists[name] then
         fail("%s %s is documented, but does not exist", what, name)
      end
   end
end

-- The ids that begin with the prefix, without it
local function idsWith (ids, prefix)
   local names = {}
   for id in pairs(ids) do
      if id:sub(1, #prefix) == prefix then
         names[id:sub(#prefix + 1)] = true
      end
   end
   return names
end

local function checkNames (doc, ids)
   local methods = namesIn("src/lxplib.c", "lxp_meths%[%] = (%b{});", '{"([%w_]+)"')
   methods.__gc = nil
   compare("method", idsWith(ids, "parser:"), methods)

   -- Callbacks are the headings with "parser" as their first parameter
   local callbacks, constants, limits = {}, {}, {}
   doc:walk({
      Header = function (header)
         local name = stringify(header):match("^([%w_]+)%(parser")
         if name then
            callbacks[name] = true
         end
      end,
      Code = function (code)
         local name = code.text:match("^lxp%.(_[%w_]+)$")
         if name then
            constants[name] = true
         end
      end,
      -- The limits are in the first column of the tables with a default value
      Table = function (element)
         local title = element.head.rows[1].cells[2]
         if title and stringify(title.contents) == "Default" then
            for _, row in ipairs(element.bodies[1].body) do
               limits[stringify(row.cells[1].contents)] = true
            end
         end
      end
   })
   compare("callback", callbacks,
           namesIn("src/lxplib.c", "validkeys%[%] = (%b{});", '"([%w_]+)"'))
   compare("value", constants,
           namesIn("src/lxplib.c", "\nstatic void set_info %b() (%b{})",
                   'lua_pushliteral %(L, "(_[%w_]+)"%)'))
   compare("limit", limits,
           namesIn("src/lxp/threat.lua", "\nlocal defaults = (%b{})",
                   "\n%s*([%w_]+) = "))

   compare("function of lxp", { new = ids["lxp.new"] },
           namesIn("src/lxplib.c", "lxp_funcs%[%] = (%b{});", '{"([%w_]+)"'))
   compare("function of lxp.threat", idsWith(ids, "threat."), { new = true })
   for _, module in ipairs({ "lom", "totable" }) do
      local functions = namesIn("src/lxp/" .. module .. ".lua", "\nreturn (%b{})",
                          "\n%s*([%w_]+) = ")
      functions.compact = nil -- internal, see the comment there
      compare("function of lxp." .. module, idsWith(ids, module .. "."), functions)
   end
end

function Pandoc (doc)
   doc = doc:walk({ Header = setId })
   checkNames(doc, checkLinks(doc))
   return doc
end
