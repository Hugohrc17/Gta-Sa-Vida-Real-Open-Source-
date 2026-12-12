"""Lê um minidump do Windows (.dmp) e diz onde foi o erro: código da exceção, endereço e o módulo (exe/dll/asi).
Uso: python -I tools/ler_minidump.py arquivo.dmp"""
import struct, sys


def ler(caminho):
    d = open(caminho, 'rb').read()
    assert d[:4] == b'MDMP', 'não é minidump'
    n, rva_dir = struct.unpack_from('<II', d, 8)
    streams = {}
    for i in range(n):
        tipo, tam, rva = struct.unpack_from('<III', d, rva_dir + i * 12)
        streams[tipo] = (rva, tam)

    def nome(rva):
        ln = struct.unpack_from('<I', d, rva)[0]
        return d[rva + 4:rva + 4 + ln].decode('utf-16-le', 'replace')

    mods = []
    if 4 in streams:                                   # ModuleListStream
        rva, _ = streams[4]
        qtd = struct.unpack_from('<I', d, rva)[0]
        for i in range(qtd):
            o = rva + 4 + i * 108
            base, tam = struct.unpack_from('<QI', d, o)
            rva_nome = struct.unpack_from('<I', d, o + 20)[0]
            mods.append((base, tam, nome(rva_nome)))
    if 6 in streams:                                   # ExceptionStream
        rva, _ = streams[6]
        tid = struct.unpack_from('<I', d, rva)[0]
        codigo, flags, rec, end = struct.unpack_from('<IIQQ', d, rva + 8)
        nparams = struct.unpack_from('<I', d, rva + 8 + 24)[0]
        params = struct.unpack_from('<%dQ' % min(nparams, 15), d, rva + 8 + 32) if nparams else ()
        print('thread %d  exceção 0x%08X  endereço 0x%X' % (tid, codigo, end))
        if codigo == 0xC0000005 and len(params) >= 2:
            print('  acesso inválido: %s em 0x%X' % ({0: 'leitura', 1: 'escrita', 8: 'execução'}.get(params[0], params[0]), params[1]))
        for base, tam, nm in mods:
            if base <= end < base + tam:
                print('  módulo: %s  +0x%X' % (nm, end - base))
                break
        else:
            print('  endereço fora de qualquer módulo')
    else:
        print('sem ExceptionStream')
    # pilha da thread do erro: endereços que caem dentro de módulos (prováveis retornos de chamada)
    if 3 in streams and 6 in streams:
        rva, _ = streams[3]
        qtd = struct.unpack_from('<I', d, rva)[0]
        mem = {}
        for i in range(qtd):
            o = rva + 4 + i * 48
            t_id = struct.unpack_from('<I', d, o)[0]
            ini, tam_m, rva_m = struct.unpack_from('<QII', d, o + 24)
            mem[t_id] = (ini, d[rva_m:rva_m + tam_m])
        tid = struct.unpack_from('<I', d, streams[6][0])[0]
        if tid in mem:
            ini, bloco = mem[tid]
            print('\npilha da thread %d (%d bytes), endereços em módulos (de cima para baixo):' % (tid, len(bloco)))
            vistos = 0
            for k in range(0, len(bloco) - 7, 8):
                v = struct.unpack_from('<Q', bloco, k)[0]
                for base, tam, nm in mods:
                    if base <= v < base + tam:
                        curto = nm.split('\\')[-1]
                        if curto.lower() not in ('ntdll.dll', 'kernelbase.dll', 'kernel32.dll', 'gta5.exe'):
                            print('  [+0x%04X] %s +0x%X' % (k, curto, v - base))
                            vistos += 1
                        break
                if vistos >= 60:
                    break
    print('\nmódulos de mods carregados:')
    for base, tam, nm in mods:
        if any(k in nm.lower() for k in ('.asi', 'scripthook', 'luav', 'menyoo', 'openiv', 'dinput8')):
            print('  0x%X  %s' % (base, nm))


if __name__ == '__main__':
    ler(sys.argv[1])
