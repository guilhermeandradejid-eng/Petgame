# junta.py saida.png colunas img1 img2 ... : folha de contato simples
import sys
from PIL import Image
out=sys.argv[1]; cols=int(sys.argv[2]); ims=[Image.open(p).convert('RGB') for p in sys.argv[3:]]
w,h=ims[0].size; rows=(len(ims)+cols-1)//cols
F=Image.new('RGB',(w*cols,h*rows))
for i,im in enumerate(ims): F.paste(im.resize((w,h)),((i%cols)*w,(i//cols)*h))
F.save(out)
