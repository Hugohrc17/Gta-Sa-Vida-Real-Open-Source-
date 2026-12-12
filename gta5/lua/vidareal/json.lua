-- vidareal/json.lua - Leitura e escrita de JSON em Lua puro (o MoonLoader do SA tinha decodeJson embutido; o LuaV não tem).
-- J.decode(texto) -> valor ; J.encode(valor) -> texto indentado (o encoder do SA não roda em Lua 5.4+, este roda em todos).

local M = {}

local function erro(s, i, msg) error(string.format('JSON inválido na posição %d: %s', i, msg), 0) end

local function espacos(s, i)
  local _, f = s:find('^[ \n\r\t]*', i)
  return f + 1
end

local function utf8(cp)
  if cp < 0x80 then return string.char(cp)
  elseif cp < 0x800 then return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then
    return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  end
  return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40,
    0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

local ESC = { ['"'] = '"', ['\\'] = '\\', ['/'] = '/', b = '\b', f = '\f', n = '\n', r = '\r', t = '\t' }

local valor

local function texto(s, i)
  local partes, j = {}, i + 1
  while true do
    local a = s:find('["\\]', j)
    if not a then erro(s, i, 'texto sem fim') end
    partes[#partes + 1] = s:sub(j, a - 1)
    if s:sub(a, a) == '"' then return table.concat(partes), a + 1 end
    local e = s:sub(a + 1, a + 1)
    if e == 'u' then
      local cp = tonumber(s:sub(a + 2, a + 5), 16) or erro(s, a, '\\u inválido')
      local prox = a + 6
      if cp >= 0xD800 and cp <= 0xDBFF and s:sub(prox, prox + 1) == '\\u' then      -- par substituto (emoji etc.)
        local baixo = tonumber(s:sub(prox + 2, prox + 5), 16)
        if baixo and baixo >= 0xDC00 and baixo <= 0xDFFF then
          cp = 0x10000 + (cp - 0xD800) * 0x400 + (baixo - 0xDC00)
          prox = prox + 6
        end
      end
      partes[#partes + 1] = utf8(cp)
      j = prox
    else
      partes[#partes + 1] = ESC[e] or erro(s, a, 'escape inválido')
      j = a + 2
    end
  end
end

local function numero(s, i)
  local n = s:match('^-?%d+%.?%d*[eE]?[-+]?%d*', i)
  if not n or n == '' then erro(s, i, 'número inválido') end
  return tonumber(n) or erro(s, i, 'número inválido'), i + #n
end

local function objeto(s, i)
  local t = {}
  i = espacos(s, i + 1)
  if s:sub(i, i) == '}' then return t, i + 1 end
  while true do
    if s:sub(i, i) ~= '"' then erro(s, i, 'esperava uma chave') end
    local k
    k, i = texto(s, i)
    i = espacos(s, i)
    if s:sub(i, i) ~= ':' then erro(s, i, 'esperava ":"') end
    t[k], i = valor(s, espacos(s, i + 1))
    i = espacos(s, i)
    local c = s:sub(i, i)
    if c == '}' then return t, i + 1 end
    if c ~= ',' then erro(s, i, 'esperava "," ou "}"') end
    i = espacos(s, i + 1)
  end
end

local function lista(s, i)
  local t, n = {}, 0
  i = espacos(s, i + 1)
  if s:sub(i, i) == ']' then return t, i + 1 end
  while true do
    n = n + 1
    t[n], i = valor(s, i)
    i = espacos(s, i)
    local c = s:sub(i, i)
    if c == ']' then return t, i + 1 end
    if c ~= ',' then erro(s, i, 'esperava "," ou "]"') end
    i = espacos(s, i + 1)
  end
end

valor = function(s, i)
  i = espacos(s, i)
  local c = s:sub(i, i)
  if c == '{' then return objeto(s, i)
  elseif c == '[' then return lista(s, i)
  elseif c == '"' then return texto(s, i)
  elseif s:sub(i, i + 3) == 'true' then return true, i + 4
  elseif s:sub(i, i + 4) == 'false' then return false, i + 5
  elseif s:sub(i, i + 3) == 'null' then return nil, i + 4
  end
  return numero(s, i)
end

function M.decode(s)
  local v, i = valor(s, 1)
  i = espacos(s, i)
  if i <= #s then erro(s, i, 'sobrou texto depois do JSON') end
  return v
end

-- encode com indentação (mesmo formato do SA: chaves em ordem; chaves com '_' são estado temporário e não são salvas)
local function ehArray(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  if n == 0 then return false end
  for i = 1, n do if t[i] == nil then return false end end
  return true
end

local function escapar(s)
  return (s:gsub('[%c"\\]', function(ch)
    if ch == '"' then return '\\"' elseif ch == '\\' then return '\\\\'
    elseif ch == '\n' then return '\\n' elseif ch == '\r' then return '\\r' elseif ch == '\t' then return '\\t' end
    return string.format('\\u%04x', ch:byte())
  end))
end

local function enc(v, nivel)
  local tv = type(v)
  if tv == 'table' then
    local pad, fim, partes = string.rep('  ', nivel + 1), string.rep('  ', nivel), {}
    if ehArray(v) then
      for _, x in ipairs(v) do partes[#partes + 1] = pad .. enc(x, nivel + 1) end
      return '[\n' .. table.concat(partes, ',\n') .. '\n' .. fim .. ']'
    end
    local chaves = {}
    for k in pairs(v) do
      local ks = tostring(k)
      if ks:sub(1, 1) ~= '_' then chaves[#chaves + 1] = ks end
    end
    if #chaves == 0 then return '{}' end
    table.sort(chaves)
    for _, ks in ipairs(chaves) do
      local x = v[ks]
      if x == nil then x = v[tonumber(ks)] end
      partes[#partes + 1] = pad .. '"' .. escapar(ks) .. '": ' .. enc(x, nivel + 1)
    end
    return '{\n' .. table.concat(partes, ',\n') .. '\n' .. fim .. '}'
  elseif tv == 'string' then
    return '"' .. escapar(v) .. '"'
  elseif tv == 'number' then
    if v ~= v or v == math.huge or v == -math.huge then return '0' end
    if v == math.floor(v) and math.abs(v) < 1e15 then return string.format('%d', v) end
    return string.format('%.4f', v)
  elseif tv == 'boolean' then
    return tostring(v)
  end
  return 'null'
end

function M.encode(v) return enc(v, 0) end

return M
