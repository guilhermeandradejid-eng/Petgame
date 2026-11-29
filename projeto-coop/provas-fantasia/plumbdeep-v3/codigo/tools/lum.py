import sys
import numpy as np
from PIL import Image
for f in sys.argv[1:]:
    a=np.asarray(Image.open(f).convert('RGB')).astype(float)/255
    l=0.2126*a[...,0]+0.7152*a[...,1]+0.0722*a[...,2]
    print('%-40s media %.3f p5 %.3f p50 %.3f p95 %.3f  rgb %s'%(f.split('/')[-1], l.mean(), *np.percentile(l,[5,50,95]), np.round(a.reshape(-1,3).mean(0),3)))
