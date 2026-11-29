# Monta entrega/ataques.png: tiras de poses-chave (motor) + fichas de timing (assets/fichas3.json).
import sys, json; sys.path.insert(0, 'tools2')
from PIL import Image, ImageDraw
from pagina import pagina, fonte
F = json.load(open('proj/assets/fichas3.json'))
f2 = fonte(18, True, False); f3 = fonte(16, False, False)
def ficha_img(nome, ats):
    W = 2400; H = 60 + 86 * len(ats); im = Image.new('RGB', (W, H), (30, 32, 40)); d = ImageDraw.Draw(im)
    d.text((20, 12), 'Ficha de timing (quadros a 60 fps)', font=f2, fill=(236, 228, 214))
    esc = 1500 / 72.0; x0 = 300
    for k in range(0, 73, 6):
        d.line([(x0 + k * esc, 44), (x0 + k * esc, H - 6)], fill=(55, 58, 68)); d.text((x0 + k * esc - 6, 22), str(k), font=f3, fill=(140, 140, 150))
    for i, (a, rot) in enumerate(ats):
        fc = F[nome][a]; y = 52 + 86 * i
        d.text((20, y + 12), rot, font=f2, fill=(236, 228, 214))
        t = ('antecipação %d-%d · ativo %d-%d · CONTATO %d · recuperação %d-%d · cancela %d · hit-stop %d q · tremor %.2f · knockback %.1f · avanço %.2f m%s' % (
            fc['antecipacao'][0], fc['antecipacao'][1], fc['ativo'][0], fc['ativo'][1], fc['contato'], fc['recuperacao'][0], fc['recuperacao'][1],
            fc['cancelamento'], fc['hitstop'], fc['tremor'], fc['knockback'], fc['avanco'], (' · câmera lenta %d q' % fc['camera_lenta']) if fc.get('camera_lenta') else ''))
        d.text((x0, y + 52), t, font=f3, fill=(190, 184, 176))
        def bar(a0, a1, c): d.rectangle([x0 + a0 * esc, y + 8, x0 + a1 * esc, y + 38], fill=c)
        bar(*fc['antecipacao'], (70, 110, 170)); bar(*fc['ativo'], (230, 140, 50)); bar(*fc['recuperacao'], (95, 95, 105))
        c = fc['contato']; d.rectangle([x0 + c * esc - 3, y + 2, x0 + c * esc + 3, y + 44], fill=(255, 255, 255))
        hs = fc['hitstop']; d.rectangle([x0 + c * esc + 4, y + 2, x0 + c * esc + 4 + hs * esc, y + 8], fill=(255, 80, 170))
        cc = fc['cancelamento']; d.polygon([(x0 + cc * esc, y + 38), (x0 + cc * esc - 7, y + 50), (x0 + cc * esc + 7, y + 50)], fill=(120, 220, 140))
    return im
leg = ('Legenda das fichas: azul = antecipação, laranja = ativo (smear), branco = quadro de contato (hitbox, hit-stop, flash, faísca, tremor e efeito acontecem no MESMO quadro), '
       'magenta = duração do hit-stop, triângulo verde = abre a janela de cancelamento para o próximo golpe, cinza = recuperação. 60 fps. O tamanho do tremor, do anel e do knockback é proporcional ao peso.')
P = [('cavaleiro', 'CAVALEIRO — espada média e escudo pesado: corte, revés, golpe descendente (curto-curto-LONGO); o terceiro com 16 q de antecipação, pés plantados, quadril na frente, hit-stop 9 q, câmera lenta e anel no chão; pancada de escudo com investida curta',
      [('ataque1', '1 corte'), ('ataque2', '2 revés'), ('ataque3', '3 descendente'), ('escudo', 'pancada de escudo'), ('recepcao', 'recepção')],
      ['guarda', 'antecipa', 'contato', 'segue', 'antecipa', 'contato', 'segue', 'ergue', 'segura', 'CRAVA', 'arranca']),
     ('arqueira', 'ARQUEIRA — tensão e soltura: puxa com o corpo inteiro (torce 42°), segura, solta com recuo do arco e do tronco; dois tiros rápidos e o tiro carregado com pausa de 12 q no pico (o corpo treme), recuo com passo atrás',
      [('ataque1', '1 tiro rápido'), ('ataque2', '2 tiro rápido'), ('ataque3', '3 tiro carregado'), ('recepcao', 'recepção')],
      ['guarda', 'encaixa', 'puxa', 'SOLTA', 'recuo', 'encaixa', 'puxa longo', 'pico', 'SOLTA', 'recuo', 'respira']),
     ('maga', 'MAGA — conjuração: recolhe o cajado (o cristal acende), estoca e recua; varre em arco; a conjuração ergue o cajado com as duas mãos, o manto infla e o chapéu sacode, segura tremendo, crava à frente',
      [('ataque1', '1 Estalo'), ('ataque2', '2 varredura'), ('ataque3', '3 conjuração'), ('recepcao', 'recepção')],
      ['guarda', 'recolhe', 'SOLTA', 'recuo', 'antecipa', 'varre', 'segue', 'ergue', 'pico', 'CRAVA', 'recupera']),
     ('clerigo', 'CLÉRIGO — pesado e firme: maça em arco largo, a cabeça da maça atrasa por inércia (mola) e continua depois do contato; revés subindo; bênção com a lanterna sagrada erguida e esmagar no chão (consagra)',
      [('ataque1', '1 marretada'), ('ataque2', '2 revés'), ('ataque3', '3 bênção+esmaga'), ('recepcao', 'recepção')],
      ['guarda', 'ergue', 'ESMAGA', 'ergue de novo', 'antecipa', 'contato', 'bênção', 'luz', 'carrega', 'ESMAGA', 'segura'])]
fx = []
for n, t, ats, labs in P:
    fx.append(('out3/atq/%s.png' % n, t, labs))
    fx.append((ficha_img(n, ats), '', None))
pagina('Ataques: ritmo e peso por classe — tiras de poses-chave do combo e fichas de timing', leg, fx, sys.argv[1] if len(sys.argv) > 1 else 'entrega3/ataques.png')
