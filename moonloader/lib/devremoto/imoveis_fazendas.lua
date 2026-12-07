-- Fazendas de MODS (pack Bootz Ranchos, em modloader/Ranchos Bootz). Casa que se entra a pe: interior = 0, o 'interior' fica no proprio mapa.
-- Linha: { id, nome, rotulo, bairro, cidade, tipo = 'fazenda', caminhavel = true, quartos, area, preco, interior = 0,
--   ex, ey, ez, ea (porta por fora), sx, sy, sz, sa (onde voce aparece ao sair), ix, iy, iz, ia (onde aparece ao entrar), px, py, pz (porta por dentro) }.
-- A porta de fora e estimada: o cheat DEVFAZENDA (de frente para a porta) corrige a da fazenda mais proxima.
return {
  { id = 'fz02', nome = 'Cabana Rustica em Dillimore', rotulo = 'Cabana', bairro = 'Dillimore leste', cidade = 'Red County', tipo = 'fazenda', caminhavel = true,
    quartos = 2, area = 70, preco = 620000, interior = 0,
    ex = 1109.8, ey = -309.3, ez = 74.6, ea = -90, sx = 1107.5, sy = -309.3, sz = 74.1, sa = -90,
    ix = 1119.5, iy = -312.5, iz = 74.1, ia = 90, px = 1113.0, py = -309.3, pz = 74.1 },
}
