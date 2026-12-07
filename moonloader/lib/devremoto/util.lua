-- devremoto/util.lua - Funções auxiliares (sem chamadas do jogo).
local U = {}

function U.clamp(v, a, b) return math.max(a, math.min(b, v)) end

function U.sortearInt(rng, a, b) return a + math.floor(rng() * (b - a + 1)) end

function U.sortearItem(rng, lista) return lista[U.sortearInt(rng, 1, #lista)] end

function U.sortearPeso(rng, lista)
  local total = 0
  for _, x in ipairs(lista) do total = total + x.peso end
  local r = rng() * total
  for _, x in ipairs(lista) do
    r = r - x.peso
    if r < 0 then return x end
  end
  return lista[#lista]
end

function U.arredondar(v, passo) return math.floor(v / passo + 0.5) * passo end

function U.copia(v)
  if type(v) ~= 'table' then return v end
  local r = {}
  for k, x in pairs(v) do r[k] = U.copia(x) end
  return r
end

function U.preencher(dst, src)
  for k, v in pairs(src) do
    if dst[k] == nil then dst[k] = U.copia(v)
    elseif type(v) == 'table' and type(dst[k]) == 'table' and next(v) ~= nil and v[1] == nil then
      U.preencher(dst[k], v)
    end
  end
  return dst
end

function U.dinheiro(v)
  local neg = v < 0
  local s = tostring(math.floor(math.abs(v) + 0.5))
  local r = s:reverse():gsub('(%d%d%d)', '%1.'):reverse():gsub('^%.', '')
  return (neg and '-' or '') .. r
end

-- Calendário do jogo: o dia é um contador (dia 1, 2, 3...). Para mostrar, cada mês tem 30 dias e o ano 12 meses.
U.MESES = { 'Jan', 'Fev', 'Mar', 'Abr', 'Mai', 'Jun', 'Jul', 'Ago', 'Set', 'Out', 'Nov', 'Dez' }
function U.data(dia)
  local d = math.max(0, math.floor(dia) - 1)
  local mes = math.floor(d / 30)
  local ano = math.floor(mes / 12)
  local txt = string.format('%d %s', d % 30 + 1, U.MESES[mes % 12 + 1])
  if ano > 0 then txt = txt .. ' (ano ' .. (ano + 1) .. ')' end
  return txt
end

function U.horasMin(minutos)
  minutos = math.floor(minutos)
  return string.format('%dh%02d', math.floor(minutos / 60), minutos % 60)
end

-- "agora" é o relógio absoluto em minutos de jogo: dia * 1440 + hora * 60 + minuto
-- Dia da semana de um dia de jogo: 0 = segunda ... 6 = domingo (o dia 1 é uma segunda)
function U.diaSemana(dia) return (dia - 1) % 7 end
function U.fimDeSemana(dia) return U.diaSemana(dia) >= 5 end

function U.relogio(agora)
  local dia = math.floor(agora / 1440)
  local m = agora % 1440
  return dia, math.floor(m / 60), m % 60
end

function U.textoPrazo(minutos)
  if minutos <= 0 then return 'expirado' end
  if minutos >= 1440 then return string.format('%dd %dh', math.floor(minutos / 1440), math.floor((minutos % 1440) / 60)) end
  return U.horasMin(minutos)
end

-- Texto para a fonte do GTA (sem acentos)
local SEM_ACENTO = {
  ['á']='a',['à']='a',['â']='a',['ã']='a',['é']='e',['ê']='e',['í']='i',['ó']='o',['ô']='o',['õ']='o',
  ['ú']='u',['ç']='c',['Á']='A',['À']='A',['Â']='A',['Ã']='A',['É']='E',['Ê']='E',['Í']='I',['Ó']='O',
  ['Ô']='O',['Õ']='O',['Ú']='U',['Ç']='C',
}
function U.ascii(s)
  return (s:gsub('[\195][\128-\191]', function(ch) return SEM_ACENTO[ch] or '?' end))
end

return U
