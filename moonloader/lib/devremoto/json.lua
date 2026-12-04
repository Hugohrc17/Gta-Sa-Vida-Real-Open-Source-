-- devremoto/json.lua - Encoder JSON com indentação (legível para editar à mão).
-- Para ler, use decodeJson do MoonLoader.

local M = {}

local function ehArray(t)
  local n = 0
  for _ in pairs(t) do n = n + 1 end
  if n == 0 then return false end
  for i = 1, n do
    if t[i] == nil then return false end
  end
  return true
end

local function escapar(s)
  s = s:gsub('\\', '\\\\')
  s = s:gsub('"', '\\"')
  s = s:gsub('\n', '\\n')
  return s
end

local function valor(v, nivel)
  local tv = type(v)
  if tv == 'table' then
    local pad = string.rep('  ', nivel + 1)
    local fim = string.rep('  ', nivel)
    local partes = {}
    if ehArray(v) then
      for _, x in ipairs(v) do partes[#partes + 1] = pad .. valor(x, nivel + 1) end
      return '[\n' .. table.concat(partes, ',\n') .. '\n' .. fim .. ']'
    end
    local chaves = {}
    for k in pairs(v) do
      k = tostring(k)
      if k:sub(1, 1) ~= '_' then chaves[#chaves + 1] = k end -- '_' = estado temporário, não salva
    end
    if #chaves == 0 then return '{}' end
    table.sort(chaves)
    for _, k in ipairs(chaves) do
      partes[#partes + 1] = pad .. '"' .. escapar(k) .. '": ' .. valor(v[k], nivel + 1)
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

function M.encode(v) return valor(v, 0) end

return M
