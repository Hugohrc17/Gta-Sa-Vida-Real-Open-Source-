@echo off
rem Copia o mod para o GTA. Nao sobrescreve o save (moonloader\config\dev_remoto.json).
set GTA=D:\GTA San Andreas

if not exist "%GTA%\moonloader" (
  echo [ERRO] MoonLoader nao encontrado em "%GTA%\moonloader".
  pause
  exit /b 1
)

copy /Y "%~dp0moonloader\dev_remoto.lua" "%GTA%\moonloader\dev_remoto.lua"
if exist "%GTA%\moonloader\lib\devremoto" rmdir /S /Q "%GTA%\moonloader\lib\devremoto"
xcopy /E /I /Y "%~dp0moonloader\lib\devremoto" "%GTA%\moonloader\lib\devremoto"
xcopy /E /I /Y "%~dp0moonloader\recursos" "%GTA%\moonloader\recursos"
rem Moveis (ModLoader) e o IDE deles (a linha IDE DATA\MAPS\DEVREMOTO_OBJETOS.IDE ja esta no gta.dat)
if exist "%GTA%\modloader\DevRemoto Objetos" rmdir /S /Q "%GTA%\modloader\DevRemoto Objetos"
xcopy /E /I /Y "%~dp0modloader\DevRemoto Objetos" "%GTA%\modloader\DevRemoto Objetos"
copy /Y "%~dp0modloader\DevRemoto Objetos\devremoto_objetos.ide" "%GTA%\data\maps\DEVREMOTO_OBJETOS.IDE"
rem Carros otimizados: desativados (o Onix ficou facetado; o Huntley original deve ser restaurado)
if exist "%GTA%\modloader\Carros Otimizados" rmdir /S /Q "%GTA%\modloader\Carros Otimizados"
if exist "%GTA%\modloader\Huntley Otimizado" rmdir /S /Q "%GTA%\modloader\Huntley Otimizado"
if exist "%GTA%\modloader\Icone Posto" rmdir /S /Q "%GTA%\modloader\Icone Posto"
xcopy /E /I /Y "%~dp0modloader\Icone Posto" "%GTA%\modloader\Icone Posto"
rem Sinalizacao BR: lombadas e placas pelo mapa (precisa dos mods Lombadas Brasileiras e TCGTABR - Placas de Transito)
if exist "%GTA%\modloader\Sinalizacao BR (DevRemoto)" rmdir /S /Q "%GTA%\modloader\Sinalizacao BR (DevRemoto)"
xcopy /E /I /Y "%~dp0modloader\Sinalizacao BR (DevRemoto)" "%GTA%\modloader\Sinalizacao BR (DevRemoto)"
echo.
echo Instalado. Abra o jogo e veja "%GTA%\moonloader\moonloader.log".
pause
