@echo off
rem Remove o V HUD e restaura o bass.dll anterior
set GTA=D:\GTA San Andreas
if exist "%GTA%\scripts\VHud.asi" del /Q "%GTA%\scripts\VHud.asi"
if exist "%GTA%\scripts\VHud" rmdir /S /Q "%GTA%\scripts\VHud"
if exist "%GTA%\_backup_antes_vhud\bass.dll" copy /Y "%GTA%\_backup_antes_vhud\bass.dll" "%GTA%\bass.dll"
echo V HUD removido.
pause
