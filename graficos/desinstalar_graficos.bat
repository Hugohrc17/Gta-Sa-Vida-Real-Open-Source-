@echo off
rem Remove somente os arquivos criados pelo instalar_graficos.py
set GTA=D:\GTA San Andreas
if exist "%GTA%\d3d9.dll" del /Q "%GTA%\d3d9.dll"
if exist "%GTA%\reshade-shaders\Shaders\Blending.fxh" del /Q "%GTA%\reshade-shaders\Shaders\Blending.fxh"
if exist "%GTA%\reshade-shaders\Shaders\Daltonize.fx" del /Q "%GTA%\reshade-shaders\Shaders\Daltonize.fx"
if exist "%GTA%\reshade-shaders\Shaders\Deband.fx" del /Q "%GTA%\reshade-shaders\Shaders\Deband.fx"
if exist "%GTA%\reshade-shaders\Shaders\DisplayDepth.fx" del /Q "%GTA%\reshade-shaders\Shaders\DisplayDepth.fx"
if exist "%GTA%\reshade-shaders\Shaders\DisplayDepth_L10N.fxh" del /Q "%GTA%\reshade-shaders\Shaders\DisplayDepth_L10N.fxh"
if exist "%GTA%\reshade-shaders\Shaders\DrawText.fxh" del /Q "%GTA%\reshade-shaders\Shaders\DrawText.fxh"
if exist "%GTA%\reshade-shaders\Shaders\LUT.fx" del /Q "%GTA%\reshade-shaders\Shaders\LUT.fx"
if exist "%GTA%\reshade-shaders\Shaders\Macros.fxh" del /Q "%GTA%\reshade-shaders\Shaders\Macros.fxh"
if exist "%GTA%\reshade-shaders\Shaders\ReShade.fxh" del /Q "%GTA%\reshade-shaders\Shaders\ReShade.fxh"
if exist "%GTA%\reshade-shaders\Shaders\ReShadeUI.fxh" del /Q "%GTA%\reshade-shaders\Shaders\ReShadeUI.fxh"
if exist "%GTA%\reshade-shaders\Shaders\TriDither.fxh" del /Q "%GTA%\reshade-shaders\Shaders\TriDither.fxh"
if exist "%GTA%\reshade-shaders\Shaders\UIMask.fx" del /Q "%GTA%\reshade-shaders\Shaders\UIMask.fx"
if exist "%GTA%\reshade-shaders\Textures\FontAtlas.png" del /Q "%GTA%\reshade-shaders\Textures\FontAtlas.png"
if exist "%GTA%\reshade-shaders\Textures\lut.png" del /Q "%GTA%\reshade-shaders\Textures\lut.png"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/ASCII.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/ASCII.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Border.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Border.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/CAS.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/CAS.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/CRT.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/CRT.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Cartoon.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Cartoon.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/ChromaticAberration.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/ChromaticAberration.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/ColorMatrix.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/ColorMatrix.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Compare.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Compare.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Curves.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Curves.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/DPX.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/DPX.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/FXAA.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/FXAA.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/FXAA.fxh" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/FXAA.fxh"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/FakeHDR.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/FakeHDR.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/FilmGrain.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/FilmGrain.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Layer.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Layer.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Levels.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Levels.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/LiftGammaGain.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/LiftGammaGain.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/LumaSharpen.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/LumaSharpen.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Monochrome.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Monochrome.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Nostalgia.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Nostalgia.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/SMAA.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/SMAA.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/SMAA.fxh" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/SMAA.fxh"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Sepia.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Sepia.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Splitscreen.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Splitscreen.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Technicolor.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Technicolor.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Technicolor2.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Technicolor2.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Template.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Template.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Tonemap.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Tonemap.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Vibrance.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Vibrance.fx"
if exist "%GTA%\reshade-shaders\Shaders\SweetFX/Vignette.fx" del /Q "%GTA%\reshade-shaders\Shaders\SweetFX/Vignette.fx"
if exist "%GTA%\reshade-shaders\Textures\SweetFX/AreaTex.png" del /Q "%GTA%\reshade-shaders\Textures\SweetFX/AreaTex.png"
if exist "%GTA%\reshade-shaders\Textures\SweetFX/Layer.png" del /Q "%GTA%\reshade-shaders\Textures\SweetFX/Layer.png"
if exist "%GTA%\reshade-shaders\Textures\SweetFX/SearchTex.png" del /Q "%GTA%\reshade-shaders\Textures\SweetFX/SearchTex.png"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_bloom.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_bloom.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_common.fxh" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_common.fxh"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_deband.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_deband.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_dof.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_dof.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_lightroom.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_lightroom.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_mxao.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_mxao.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_sharp.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_sharp.fx"
if exist "%GTA%\reshade-shaders\Shaders\qUINT_ssr.fx" del /Q "%GTA%\reshade-shaders\Shaders\qUINT_ssr.fx"
if exist "%GTA%\ReShade.ini" del /Q "%GTA%\ReShade.ini"
if exist "%GTA%\ReShadePreset.ini" del /Q "%GTA%\ReShadePreset.ini"
if exist "%GTA%\scripts\skygfx.asi" del /Q "%GTA%\scripts\skygfx.asi"
if exist "%GTA%\scripts\skygfx.ini" del /Q "%GTA%\scripts\skygfx.ini"
if exist "%GTA%\neo\carTweakingTable.dat" del /Q "%GTA%\neo\carTweakingTable.dat"
if exist "%GTA%\neo\neo.txd" del /Q "%GTA%\neo\neo.txd"
if exist "%GTA%\scripts\SALodLights.asi" del /Q "%GTA%\scripts\SALodLights.asi"
if exist "%GTA%\scripts\SALodLights.dat" del /Q "%GTA%\scripts\SALodLights.dat"
if exist "%GTA%\scripts\III.VC.SA.LimitAdjuster.asi" del /Q "%GTA%\scripts\III.VC.SA.LimitAdjuster.asi"
if exist "%GTA%\scripts\III.VC.SA.LimitAdjuster.ini" del /Q "%GTA%\scripts\III.VC.SA.LimitAdjuster.ini"
if exist "%GTA%\reshade-shaders" rmdir /S /Q "%GTA%\reshade-shaders"
if exist "%GTA%\neo" rmdir /S /Q "%GTA%\neo"
echo Pacote grafico removido.
pause
