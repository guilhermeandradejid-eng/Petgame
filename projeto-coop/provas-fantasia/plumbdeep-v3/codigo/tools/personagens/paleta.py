# Paleta da v3 de Plumbdeep. Base: a paleta mestra de Plumbdeep (abismo frio, poças quentes, magenta reservado
# para telegrafia) com os materiais quentes pintados dos heróis da Wickwain (pele de cera, couro, lona, madeira).
# A cor base vai na cor de vértice; o shader 'pintado' faz as faixas de luz, a lavagem nos vãos e a luz de aresta.
P = {
    # abismo e luz
    'primer': '#16141A', 'ardosia_funda': '#2C3340', 'ardosia': '#4A5463', 'aresta_pedra': '#7A8594', 'musgo': '#3E5A36',
    'ciano': '#5FD6D0', 'dourado': '#E6C77A', 'ocre': '#8A5C34', 'osso': '#D8CCB4', 'forja': '#E8833A', 'azul_negro': '#141C2B',
    'violeta': '#5E4A86', 'chumbo': '#9AA0A8', 'primer_cinza': '#8C8A86', 'magenta': '#F03C9E', 'sebo': '#F2DDB0', 'telha': '#B5583A',
    # jogadores (área grande) e derivadas escuras (contorno, sombra de pano)
    'ambar': '#F0A030', 'ambar_esc': '#8A4E12', 'ambar_claro': '#F6C46A',
    'cobalto': '#3E7CF0', 'cobalto_esc': '#1C3A86', 'cobalto_claro': '#7FA8F6',
    'giz': '#E9E4F0', 'giz_esc': '#7E7494', 'lavanda': '#B9A8DC',
    'veneno': '#7CD04A', 'veneno_esc': '#2E6424', 'veneno_claro': '#A8E874',
    # gente (quente, guache da Wickwain)
    'pele': '#D9B08C', 'pele_esc': '#A97E5C', 'pele_escorador': '#C98E68', 'pele_cristaleira': '#E8C6AE',
    'pele_coveira': '#B8ADA4', 'pele_gancheiro': '#A07454', 'rubor': '#C47A62', 'olheira': '#7A6670', 'cicatriz': '#D89A86',
    'couro': '#7A4A2E', 'couro_claro': '#A0683E', 'couro_esc': '#4A2E20', 'lona': '#C9B48A', 'lona_esc': '#8C7A5C',
    'madeira': '#8A5A36', 'madeira_clara': '#B08050', 'madeira_esc': '#5A3A24', 'cera': '#EBDDB8', 'cera_esc': '#C9A86A',
    'cal': '#E8E2D4', 'corda': '#B89660', 'corda_esc': '#7A5E36', 'resina': '#E09A2A', 'tinta': '#1C1418', 'branco_olho': '#F2EDE2',
    'ferro': '#6E7480', 'ferro_esc': '#454A54', 'bronze': '#A87A3E', 'latao': '#C8963E', 'estanho': '#A6A2AC',
    'preto_pano': '#2E2A34', 'terra': '#5E4632', 'cabelo': '#4A3224', 'ruivo': '#B4532E', 'ruivo_esc': '#7A3420', 'barba': '#5A3826',
    'quartzo': '#D8F0F4', 'geodo_casca': '#6E6258', 'geodo': '#9EE8F0', 'brasa': '#FF8A2A', 'graxa': '#3A2E26',
    # bichos do abismo (frios, escuros, um ponto de cor)
    'ouvidor': '#9A94A4', 'ouvidor_esc': '#5A5468', 'ouvidor_pele': '#B4ACB8', 'orelha_in': '#B48A9A', 'trapo': '#2E2832', 'trapo_cor': '#5A2E3A',
    'bocalume': '#3A4058', 'bocalume_esc': '#1A1E2C', 'bocalume_barriga': '#7A7488', 'carapaca': '#5A5660', 'fungo': '#7ED8C8', 'fungo_esc': '#2E6A66',
    'boca': '#3A1626', 'dente': '#D8CCB4', 'gengiva': '#6A2A3E',
    'afundado': '#8A8884', 'afundado_esc': '#55534F', 'afundado_claro': '#B0ADA6', 'lodo': '#3A3A30',
}

def rgb(h):
    if not h.startswith('#'):
        h = P[h]
    h = h.lstrip('#')
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))
