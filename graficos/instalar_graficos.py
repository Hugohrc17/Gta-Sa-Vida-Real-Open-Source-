"""Instala o pacote gráfico (ReShade leve + SkyGfx + Project 2DFX) no GTA SA.
Só cria arquivos novos; registra tudo em graficos/manifesto.txt e gera desinstalar_graficos.bat.
Uso: python -I graficos/instalar_graficos.py <pasta_dos_downloads>
"""
import os, sys, zipfile, shutil

GTA = r'D:\GTA San Andreas'
AQUI = os.path.dirname(os.path.abspath(__file__))
DL = sys.argv[1]
criados = []


def novo(caminho_rel, dados):
    destino = os.path.join(GTA, caminho_rel)
    if os.path.exists(destino):
        raise SystemExit(f'JÁ EXISTE (não vou sobrescrever): {destino}')
    os.makedirs(os.path.dirname(destino), exist_ok=True)
    with open(destino, 'wb') as f:
        f.write(dados)
    criados.append(caminho_rel)


def extrair(zip_path, prefixo_zip, destino_rel, filtro=lambda n: True):
    z = zipfile.ZipFile(zip_path)
    for n in z.namelist():
        if n.endswith('/') or not n.startswith(prefixo_zip) or not filtro(n):
            continue
        rel = n[len(prefixo_zip):]
        novo(os.path.join(destino_rel, rel), z.read(n))


# ---------------- ReShade (DirectX 9, 32 bits) ----------------
z = zipfile.ZipFile(os.path.join(DL, 'reshade', 'ReShade_Setup_6.8.0.exe'))
novo('d3d9.dll', z.read('ReShade32.dll'))
eh_shader = lambda n: n.endswith(('.fx', '.fxh'))
extrair(os.path.join(DL, 'shaders', 'slim.zip'), 'reshade-shaders-slim/Shaders/', r'reshade-shaders\Shaders', eh_shader)
extrair(os.path.join(DL, 'shaders', 'slim.zip'), 'reshade-shaders-slim/Textures/', r'reshade-shaders\Textures')
extrair(os.path.join(DL, 'sweetfx', 'sweetfx.zip'), 'SweetFX-master/Shaders/', r'reshade-shaders\Shaders', eh_shader)
extrair(os.path.join(DL, 'sweetfx', 'sweetfx.zip'), 'SweetFX-master/Textures/', r'reshade-shaders\Textures')
extrair(os.path.join(DL, 'quint', 'quint.zip'), 'qUINT-master/Shaders/', r'reshade-shaders\Shaders', eh_shader)

novo('ReShade.ini', '''[GENERAL]
EffectSearchPaths=.\\reshade-shaders\\Shaders\\**
TextureSearchPaths=.\\reshade-shaders\\Textures\\**
PresetPath=.\\ReShadePreset.ini
PerformanceMode=1
NoReloadOnInit=0

[INPUT]
KeyOverlay=36,0,0,0
KeyEffects=145,0,0,0

[OVERLAY]
TutorialProgress=4
ShowFPS=0
ShowClock=0

[SCREENSHOT]
SavePath=.\\reshade-screenshots
'''.replace('\n', '\r\n').encode('utf-8'))

novo('ReShadePreset.ini', '''Techniques=MXAO@qUINT_mxao.fx,Curves@Curves.fx,Vibrance@Vibrance.fx,LumaSharpen@LumaSharpen.fx
TechniqueSorting=MXAO@qUINT_mxao.fx,Curves@Curves.fx,Vibrance@Vibrance.fx,LumaSharpen@LumaSharpen.fx

[qUINT_mxao.fx]
MXAO_GLOBAL_SAMPLE_QUALITY_PRESET=1
MXAO_SAMPLE_RADIUS=2.0
MXAO_SSAO_AMOUNT=0.9
MXAO_SSIL_AMOUNT=0.0
MXAO_GLOBAL_RENDER_SCALE=0.75

[Curves.fx]
Contrast=0.18

[Vibrance.fx]
Vibrance=0.22

[LumaSharpen.fx]
sharp_strength=0.55
sharp_clamp=0.030
'''.replace('\n', '\r\n').encode('utf-8'))

# ---------------- SkyGfx (configurado para visual realista, não PS2) ----------------
sky = os.path.join(DL, 'skygfx', 'SkyGfx_SA_4.2b.zip')
zs = zipfile.ZipFile(sky)
novo(r'scripts\skygfx.asi', zs.read('SkyGfx_SA_4.2b/skygfx.asi'))
novo(r'scripts\skygfx.ini', '''[SkyGfx]
; Configuração realista (feita para combinar com o ReShade). Original: skygfx1.ini do pacote.
keySwitch=0
keyReload=0x7A          ; F11 recarrega este ini
ps2Modulate=0
dualPass=0
buildingPipe=Xbox       ; reflexo/iluminação dos prédios estilo Xbox
detailMaps=0
vehiclePipe=Env         ; reflexos modernos nos carros (com fresnel e brilho especular)
envMapSize=512
envShininessMult=1.0
envSpecularityMult=1.0
envPower=10.0
envFresnel=0.7
sunGlare=1
grassAddAmbient=1
grassFixPlacement=1
grassBackfaceCull=1
pedShadows=1            ; sombras dinâmicas dos personagens
stencilShadows=1        ; sombras de carros e postes
colorFilter=None        ; as cores ficam por conta do ReShade
usePCTimecyc=1
blurLeft=   0
blurTop=    0
blurRight=  0
blurBottom= 0
doRadiosity=0           ; sem o brilho/desfoque estilo PS2
disableClouds=0
disableGamma=0
neoWaterDrops=1         ; gotas de chuva na tela
neoBloodDrops=0
transparentLockon=1
lightningIlluminatesWorld=1
fixPcCarLight=1
coronaZtest=1
fixShadows=0
'''.replace('\n', '\r\n').encode('utf-8'))
extrair(sky, 'SkyGfx_SA_4.2b/neo/', 'neo')

# ---------------- Project 2DFX (luzes visíveis de longe) ----------------
z2 = zipfile.ZipFile(os.path.join(DL, '2dfx', 'SA.Project2DFX.zip'))
for n in ['SALodLights.asi', 'SALodLights.dat', 'III.VC.SA.LimitAdjuster.asi']:
    novo(os.path.join('scripts', n), z2.read(n))
# Limit Adjuster: o pool de peds fica no padrão do jogo (mudar invalida o PLAYER_PED do MoonLoader)
ini_la = z2.read('III.VC.SA.LimitAdjuster.ini').decode('latin1')
i = ini_la.index('[SALIMITS]')
ini_la = ini_la[:i] + ini_la[i:].replace('Peds = unlimited', 'Peds = 0', 1).replace('PedIntelligence = unlimited', 'PedIntelligence = 0', 1)
novo(r'scripts\III.VC.SA.LimitAdjuster.ini', ini_la.encode('latin1'))

# ---------------- manifesto e desinstalador ----------------
with open(os.path.join(AQUI, 'manifesto.txt'), 'w', encoding='utf-8') as f:
    f.write('\n'.join(criados) + '\n')
linhas = ['@echo off', 'rem Remove somente os arquivos criados pelo instalar_graficos.py', f'set GTA={GTA}']
for rel in criados:
    linhas.append(f'if exist "%GTA%\\{rel}" del /Q "%GTA%\\{rel}"')
for pasta in [r'reshade-shaders', 'neo']:
    linhas.append(f'if exist "%GTA%\\{pasta}" rmdir /S /Q "%GTA%\\{pasta}"')
linhas += ['echo Pacote grafico removido.', 'pause']
with open(os.path.join(AQUI, 'desinstalar_graficos.bat'), 'w', encoding='cp1252') as f:
    f.write('\r\n'.join(linhas) + '\r\n')
print(f'{len(criados)} arquivos criados.')
for rel in criados:
    if not rel.startswith('reshade-shaders') and not rel.startswith('neo'):
        print('  ', rel)
print('   + reshade-shaders\\ e neo\\')
