# mimgui v1.7.1: API usada (verificada em moonloader/lib/mimgui/*.lua)

```lua
local imgui = require 'mimgui'          -- init.lua; o __index cai em mimgui.imgui
local mostrar = imgui.new.bool(false)   -- ffi bool[1]; ler/escrever com mostrar[0]

imgui.OnInitialize(function() ... end)  -- depois que o renderer sobe (fontes, estilo)
local sub = imgui.OnFrame(
  function() return mostrar[0] end,     -- condicao: desenha quando true
  function(player) ... end)             -- desenho. player.HideCursor / player.LockPlayer
-- sub.HideCursor = false (padrao) mostra o cursor; sub.LockPlayer = true trava o jogador.
```

Funções (assinaturas em imgui.lua / cdefs.lua):
- `imgui.Begin(name, p_open(bool*|nil), flags)` / `imgui.End()`
- `imgui.SetNextWindowSize(ImVec2, cond)` / `imgui.SetNextWindowPos(ImVec2, cond, pivot ImVec2)`
- `imgui.Text(fmt, ...)`, `imgui.TextColored(ImVec4, fmt, ...)`, `imgui.TextWrapped(fmt, ...)`,
  `imgui.TextDisabled(fmt, ...)`, `imgui.BulletText(fmt, ...)`: são **printf**, então passe '%s' e o texto como argumento.
- `imgui.Button(label, ImVec2|nil) -> bool`
- `imgui.SameLine(offset_x, spacing)`, `imgui.Separator()`, `imgui.Spacing()`, `imgui.NewLine()`
- `imgui.BeginChild(id, ImVec2, border, flags)` / `imgui.EndChild()`
- `imgui.BeginTabBar(id, flags)` / `imgui.EndTabBar()`; `imgui.BeginTabItem(label, p_open, flags)` / `imgui.EndTabItem()`
- `imgui.ProgressBar(fraction, ImVec2|nil, overlay|nil)`
- `imgui.PushStyleColor(imgui.Col.X, ImVec4)` / `imgui.PopStyleColor(count)`
- `imgui.PushIDInt(n)` / `imgui.PushIDStr(s)` / `imgui.PopID()`. **Não existe `imgui.PushID`.**
- `imgui.IsItemHovered()`, `imgui.SetTooltip(fmt, ...)`
- `imgui.ImVec2(x, y)`, `imgui.ImVec4(r, g, b, a)`
- Enums: `imgui.Col`, `imgui.WindowFlags`, `imgui.Cond` (ex.: `imgui.Cond.FirstUseEver`)

Fonte padrão: `C:\Windows\Fonts\trebucbd.ttf`, 14 px, com faixa Cirílico (que inclui Latin-1),
então acentos do português aparecem. Os textos devem estar em UTF-8.
O `.ini` de posição das janelas fica em `moonloader/config/mimgui/<script>.ini`.

## Desenho, estilo e layout (verificados)
- `local dl = imgui.GetWindowDrawList()` (ou `GetForegroundDrawList()`), com os métodos:
  `dl:AddRectFilled(a, b, colU32, rounding, corners)`, `dl:AddRect(a, b, col, rounding, corners, thickness)`,
  `dl:AddCircleFilled(c, r, col, segs)`, `dl:AddCircle(c, r, col, segs, thick)`, `dl:AddLine(a, b, col, thick)`,
  `dl:AddTriangleFilled(a, b, c, col)`, `dl:AddText(pos, col, texto)`,
  `dl:PathLineTo(p)`, `dl:PathArcTo(c, r, a0, a1, segs)`, `dl:PathFillConvex(col)`, `dl:PathClear()`.
- Cores U32: `imgui.ColorConvertFloat4ToU32(ImVec4)`. `imgui.GetColorU32(imgui.Col.X)`.
- Estilo: `local s = imgui.GetStyle()`; os campos são `WindowRounding`, `FrameRounding`, `ChildRounding`,
  `GrabRounding`, `TabRounding`, `ScrollbarRounding`, `WindowPadding` (ImVec2), `FramePadding`, `ItemSpacing`,
  `WindowBorderSize`, `FrameBorderSize`, `ChildBorderSize`, `WindowTitleAlign`, `ButtonTextAlign`,
  e `s.Colors[imgui.Col.X] = ImVec4`.
- `imgui.PushStyleVarFloat(imgui.StyleVar.X, v)`, `imgui.PushStyleVarVec2(...)` / `imgui.PopStyleVar(n)`.
- Layout: `GetCursorScreenPos()`, `GetCursorPos()`, `SetCursorPos(ImVec2)`, `SetCursorPosX/Y`,
  `GetContentRegionAvail()`, `GetWindowPos()`, `GetWindowSize()`, `Dummy(ImVec2)`, `BeginGroup/EndGroup`,
  `CalcTextSize(texto)` (ImVec2), `InvisibleButton(id, ImVec2)`, `IsItemClicked()`, `GetTime()`, `GetFontSize()`.
- `imgui.Selectable(label, selected, flags, ImVec2) -> bool`.
