-- devremoto/diagnostico.lua - Registro persistente (dev_remoto.log): sobrevive a travamentos e a novas sessões.
-- Cada linha é gravada e descarregada na hora; a última linha antes de um crash mostra o que o mod estava fazendo.

local M = { arquivo = nil }

local okffi, ffi = pcall(require, 'ffi')
local pmc, getInfo
if okffi then
  pcall(ffi.cdef, [[
    typedef struct { unsigned long cb; unsigned long PageFaultCount; size_t PeakWorkingSetSize; size_t WorkingSetSize;
      size_t QuotaPeakPagedPoolUsage; size_t QuotaPagedPoolUsage; size_t QuotaPeakNonPagedPoolUsage;
      size_t QuotaNonPagedPoolUsage; size_t PagefileUsage; size_t PeakPagefileUsage; } DR_PMC;
    int K32GetProcessMemoryInfo(void* proc, DR_PMC* p, unsigned long cb);
    void* GetCurrentProcess(void);
  ]])
  local ok = pcall(function() pmc = ffi.new('DR_PMC[1]'); pmc[0].cb = ffi.sizeof('DR_PMC'); getInfo = ffi.C.K32GetProcessMemoryInfo end)
  if not ok then pmc, getInfo = nil, nil end
end

-- memória do processo do jogo em MB: (em uso na RAM, confirmada/privada)
function M.memoria()
  if not getInfo then return nil end
  local ok, r = pcall(function()
    if getInfo(ffi.C.GetCurrentProcess(), pmc, ffi.sizeof('DR_PMC')) == 0 then return nil end
    return { ram = tonumber(pmc[0].WorkingSetSize) / 1048576, priv = tonumber(pmc[0].PagefileUsage) / 1048576 }
  end)
  return ok and r or nil
end

function M.iniciar(caminho)
  M.arquivo = caminho
  M.registrar('===== sessão iniciada =====')
end

function M.registrar(msg)
  if not M.arquivo then return end
  pcall(function()
    local f = io.open(M.arquivo, 'a')
    if f then
      f:write(os.date('%d/%m %H:%M:%S'), '  ', msg, '\n')
      f:close()
    end
  end)
end

-- rastro passo a passo (dev_remoto_trace.log): cada linha é descarregada na hora. Só é usado em janelas curtas
-- (ao entrar no carro e ao criar um carro); a ÚLTIMA linha do arquivo mostra onde o jogo parou.
function M.trace(msg)
  if not M.arquivo then return end
  pcall(function()
    if not M.tf then M.tf = io.open((M.arquivo:gsub('dev_remoto%.log$', 'dev_remoto_trace.log')), 'w') end
    if M.tf then M.tf:write(msg, string.char(10)); M.tf:flush() end
  end)
end

-- limita o arquivo (~300 KB): ao iniciar, se estiver grande, guarda só o final
function M.aparar()
  pcall(function()
    local f = io.open(M.arquivo, 'rb')
    if not f then return end
    local tam = f:seek('end')
    if tam > 300000 then
      f:seek('set', tam - 150000)
      local resto = f:read('*a')
      f:close()
      local g = io.open(M.arquivo, 'wb'); g:write(resto); g:close()
    else
      f:close()
    end
  end)
end

return M
