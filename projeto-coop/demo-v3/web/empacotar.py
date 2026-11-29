# Uso: python3 web/empacotar.py (depois de exportar o preset Web para ../demo_web_raw/godot.html).
# Empacota a exportação web (demo_web_raw) em demo_web: gzip -9 do .wasm e do .pck, partes .bin de até 14 MB,
# index.html próprio (index_modelo.html) com o manifesto das partes e o GODOT_CONFIG.
import gzip, json, os, re, shutil
AQUI = os.path.dirname(os.path.abspath(__file__))          # demo/web
B = os.path.dirname(os.path.dirname(AQUI))                 # pasta acima do projeto
RAW, OUT = B + "/demo_web_raw", B + "/demo_web"
PARTE = 14 * 1000 * 1000
shutil.rmtree(OUT, ignore_errors=True); os.makedirs(OUT)
pac = {}
for nome in ["godot.wasm", "godot.pck"]:
    dados = open(os.path.join(RAW, nome), "rb").read()
    gz = gzip.compress(dados, 9, mtime=0)
    partes = []
    for i in range(0, len(gz), PARTE):
        pn = "%s.gz.%d.bin" % (nome.replace("godot.", ""), i // PARTE)
        open(os.path.join(OUT, pn), "wb").write(gz[i:i + PARTE]); partes.append(pn)
    pac[nome] = {"tam": len(dados), "gz": len(gz), "partes": partes}
for f in ["godot.js", "godot.audio.worklet.js", "godot.audio.position.worklet.js"]:
    shutil.copy(os.path.join(RAW, f), OUT)
html = open(os.path.join(RAW, "godot.html")).read()
cfg = json.loads(re.search(r"const GODOT_CONFIG = (\{.*?\});", html).group(1))
cfg["canvasResizePolicy"] = 2
cfg["focusCanvas"] = True
m = open(AQUI + "/index_modelo.html").read()
m = m.replace("__PACOTE__", json.dumps(pac)).replace("__CONFIG__", json.dumps(cfg))
open(os.path.join(OUT, "index.html"), "w").write(m)
tot = 0
for f in sorted(os.listdir(OUT)):
    s = os.path.getsize(os.path.join(OUT, f)); tot += s
    print("%-34s %10.2f MB" % (f, s / 1e6))
print("TOTAL %.2f MB" % (tot / 1e6))
