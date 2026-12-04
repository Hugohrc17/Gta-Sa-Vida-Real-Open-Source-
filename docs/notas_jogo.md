# Notas verificadas do jogo

Fonte de cada fato indicada. Não adicionar nada aqui sem verificar.

## Instalação do usuário
- Pasta: `D:\GTA San Andreas`
- Versão: **SA 1.0 US** (confirmado em `cleo.log`: "Started on game of version: SA 1.0 us")
- Instalados: CLEO 4 (`CLEO.asi`), ModLoader (`modloader.asi`), ASI Loader (`vorbisFile.dll`),
  SilentPatch, WidescreenFix.
- **MoonLoader v.026.5-beta** instalado em 2026-12-01 a partir do zip oficial
  (blast.hk/moonloader/download.php?archive -> moonloader-026.zip; a string dentro do .asi é "v.026.5-beta").
- **mimgui v1.7.1** em `moonloader/lib/mimgui/` (github.com/THE-FYP/mimgui).
- `d3dx9_43.dll` (x86, DirectX Jun2010, assinada pela Microsoft) copiada para a pasta do jogo:
  o Windows não tinha essa DLL, e o MoonLoader.asi e o cimguidx9.dll dependem dela.
- O `bass.dll` original (2013) foi substituído pelo do MoonLoader (2018); o backup está em `_backup_antes_moonloader/`.

## Animações (extraídas de `anim/anim.img`)
Bloco `INT_OFFICE`:
`OFF_Sit_In`, `OFF_Sit_Idle_Loop`, `OFF_Sit_Type_Loop`, `OFF_Sit_Bored_Loop`,
`OFF_Sit_Drink`, `OFF_Sit_Read`, `OFF_Sit_Watch`, `OFF_Sit_Crash`.
Não existe `OFF_Sit_Out`; para levantar, usamos `clearCharTasksImmediately`.

## Celular (verificado)
- Modelo `330, cellphone` em `data/default.ide`; animações `phone_in`, `phone_talk` e `phone_out` em `anim/ped.ifp`.
- `taskUseMobilePhone(ped, true/false)` (docs/moonloader_funcoes.txt) faz o CJ pegar e guardar o celular.

## Objetos (de `data/maps/**/*.ide`)
| ID   | Nome            | TXD        |
|------|-----------------|------------|
| 1714 | kb_swivelchair1 | CJ_OFFICE  |
| 1715 | kb_swivelchair2 | CJ_OFFICE  |
| 1663 | swivelchair_B   | policechair|
| 1671 | swivelchair_A   | policechair|
| 2008 | officedesk1     | CJ_OFFICE  |
| 1998 | officedesk1l    | CJ_OFFICE  |
| 1999 | officedesk2     | CJ_OFFICE  |
| 2009 | officedesk2l    | CJ_OFFICE  |
| 2190 | PC_1            | CJ_OFFICE  |

Não há laptop vanilla (o 19893 é só do SA-MP). Se quisermos laptop, ele virá do Blender.

## API do MoonLoader
Lista completa de assinaturas: `docs/moonloader_funcoes.txt`
(origem: https://blast.hk/wiki/moonloader:functions).
- `taskPlayAnim(ped, anim, ifp, framedelta, loop, lockX, lockY, lockF, time)`: os argumentos
  foram corrigidos na v0.26.5-beta; exemplos antigos de fórum podem usar outra ordem.
- Heading do GTA: graus, 0 = norte (+Y), cresce no sentido anti-horário.
  frente = (-sin h, cos h), direita = (cos h, sin h).

## Ferramentas de modelagem (instaladas em 2026-12-01)
- Blender 4.2.23 LTS portátil: `D:erramentaslender-4.2.23-windows-x64lender.exe` (SHA256 conferido no blender.org).
  Modo portátil: configurações e plugins em `...\portable\`.
- DragonFF v1.0.0 (github.com/Parik27/DragonFF), ativo. Operadores: `bpy.ops.import_scene.dff`, `bpy.ops.export_dff.scene`.
- Teste de ida e volta feito com `pc_1.dff` do jogo: geometria preservada (137 vértices, 104 triângulos).
- Uso em script (sem abrir a janela): `blender.exe -b --python script.py`, chamando `addon_utils.enable('DragonFF')` antes.

## Objetos novos (IDE)
- O ModLoader só lê um `.ide` novo se ele estiver listado no `data/gta.dat` ("not a registered entry in the level file, ignoring").
- Foi adicionada a linha `IDE DATA\MAPS\DEVREMOTO_OBJETOS.IDE` logo após `IDE DATA\TXDCUT.IDE`
  (backup do original em `_backup_devremoto/gta.dat`). O arquivo fica no ModLoader e com uma cópia em `data/maps/`.
- IDs usados: 19901 dr_notebook, 19902 dr_notebook_g, 19903 dr_caixa_nb.
- O mod confere `isModelInCdimage` antes de `requestModel`: com ID desconhecido, `requestModel` gera exceção (opcode 0247).
