import json,sys,re,os,hashlib
from PIL import Image
scen=sys.argv[1]
here=os.path.dirname(os.path.abspath(__file__))
repo=os.path.normpath(here+'/../..')+'/'
OUT=os.environ.get('UI_SIM_OUT','/tmp/ui_sim')
hud=open(repo+'src/client/Hud.luau').read()
FILES={'Atlas':'ui_atlas3.png','LobbyAtlas':'ui_atlas4.png','HomeArena':'ui_home_arena.png','RewardAtlas':'ui_atlas_rewards.png','MenuAtlas':'ui_atlas5.png','EmoteAtlas':'ui_atlas_emotes.png','AnimeAtlas':'ui_atlas_anime.png'}
IMG={}
for f,file in FILES.items():
    m=re.search(r'Hud\.%s = "(rbxassetid://\d+)"'%f,hud)
    if m: IMG[m.group(1)]=repo+'assets/ui/'+file
SZ={p:Image.open(p).size for p in IMG.values()}
os.makedirs(OUT+'/crops',exist_ok=True)
def crop(path,rect):
    key=hashlib.md5((path+str(rect)).encode()).hexdigest()[:10]
    out=f'{OUT}/crops/{key}.png'
    if not os.path.exists(out):
        x,y,w,h=rect; Image.open(path).convert('RGBA').crop((x,y,x+w,y+h)).save(out)
    return out
def tinted(path,rect,color,grad):
    import numpy as np
    key=hashlib.md5((path+str(rect)+str(color)+json.dumps(grad)).encode()).hexdigest()[:12]
    out=f'{OUT}/crops/t{key}.png'
    if not os.path.exists(out):
        x,y,w,h=[int(v) for v in rect]
        a=np.asarray(Image.open(path).convert('RGBA').crop((x,y,x+w,y+h))).astype(np.float32)
        if grad and grad.get('color'):
            col=np.array([sample(grad['color'],(i+0.5)/h,True) for i in range(h)],np.float32)[:,None,:]/255
        else:
            col=np.ones((1,1,3),np.float32)
        a[...,:3]=a[...,:3]*col*(np.array(color,np.float32)/255)
        Image.fromarray(a.clip(0,255).astype(np.uint8)).save(out)
    return out
def rgba(c,a=1): return f'rgba({c[0]},{c[1]},{c[2]},{a:.3f})'
def lerp(a,b,t): return a+(b-a)*t
def sample(keys,t,isc):
    for i in range(len(keys)-1):
        t0,v0=keys[i];t1,v1=keys[i+1]
        if t0<=t<=t1:
            u=0 if t1==t0 else (t-t0)/(t1-t0)
            return [lerp(v0[j],v1[j],u) for j in range(3)] if isc else lerp(v0,v1,u)
    return keys[-1][1]
def gradient(g,base,alpha0):
    ck=g.get('color') or [[0,[255,255,255]],[1,[255,255,255]]]
    ak=g.get('alpha') or [[0,0],[1,0]]
    ts=sorted(set([k[0] for k in ck]+[k[0] for k in ak]))
    stops=[]
    for t in ts:
        c=sample(ck,t,True); a=sample(ak,t,False)
        c=[round(c[j]*base[j]/255) for j in range(3)]
        stops.append(f'{rgba(c,(1-a)*alpha0)} {t*100:.2f}%')
    return f'linear-gradient({g["rot"]+90}deg,{",".join(stops)})'
def node(n,pw,ph):
    c=n['c']
    if c not in('Frame','ImageLabel','TextButton','ViewportFrame','TextLabel') or not n['vis']: return ''
    kids=n['k']
    sx,ox,sy,oy=n['size']; w=pw*sx+ox; h=ph*sy+oy
    asp=[k for k in kids if k['c']=='UIAspectRatioConstraint']
    if asp:
        r=asp[0]['ratio']
        if h<=0 or w/h>r: w=h*r
        else: h=w/r
    px,pox,py,poy=n['pos']; x=pw*px+pox-n['anchor'][0]*w; y=ph*py+poy-n['anchor'][1]*h
    st=[f'position:absolute;left:{x:.2f}px;top:{y:.2f}px;width:{w:.2f}px;height:{h:.2f}px']
    tr=[]
    if n['rot']: tr.append(f'rotate({n["rot"]}deg)')
    for k in kids:
        if k['c']=='UIScale' and k['scale']!=1: tr.append(f'scale({k["scale"]})')
    if tr: st.append('transform:'+' '.join(tr)+f';transform-origin:{n["anchor"][0]*100:.0f}% {n["anchor"][1]*100:.0f}%')
    radius=''
    for k in kids:
        if k['c']=='UICorner':
            radius=f'border-radius:{k["r"][0]*min(w,h)+k["r"][1]:.2f}px'
    grad=[k for k in kids if k['c']=='UIGradient']
    inner=''
    if c=='ImageLabel' and n.get('img'):
        path=IMG.get(n['img'])
        op=1-n['it']
        tint=n['ic']!=[255,255,255] or bool(grad)
        if path and op>0.003:
            AW,AH=SZ[path]; rect=n.get('rect') or [0,0,AW,AH]
            if rect[2]==0: rect=[0,0,AW,AH]
            stype=n['st'].split('.')[-1]
            ov=gradient(grad[0],n['ic'],1) if grad else rgba(n['ic'])
            if stype=='Slice':
                f=crop(path,rect); s=n['slice']; ss=n['ss']
                T,L,R,B=s[1],s[0],rect[2]-s[2],rect[3]-s[3]
                inner+=f'<div style="position:absolute;inset:0;box-sizing:border-box;border-style:solid;border-width:{T*ss}px {R*ss}px {B*ss}px {L*ss}px;border-image:url(file://{f}) {T} {R} {B} {L} fill stretch;opacity:{op:.3f}"></div>'
            elif stype=='Tile':
                f=crop(path,rect); t=n['tile']
                inner+=f'<div style="position:absolute;inset:0;background:url(file://{f});background-size:{t[0]*w+t[1]:.2f}px {t[2]*h+t[3]:.2f}px;opacity:{op:.3f};{"-webkit-mask-image:"+gradient(grad[0],[255,255,255],1) if grad else ""}"></div>'
            else:
                kx=w/rect[2]; ky=h/rect[3]
                if tint:
                    f=tinted(path,rect,n['ic'],grad[0] if grad else None)
                    inner+=f'<img src="file://{f}" style="position:absolute;left:0;top:0;width:{w:.2f}px;height:{h:.2f}px;opacity:{op:.3f}">'
                else:
                    im=f'<img src="file://{path}" style="position:absolute;left:{-rect[0]*kx:.2f}px;top:{-rect[1]*ky:.2f}px;width:{AW*kx:.2f}px;height:{AH*ky:.2f}px">'
                    inner+=f'<div style="position:absolute;inset:0;overflow:hidden;opacity:{op:.3f}">{im}</div>'
    elif c=='ViewportFrame':
        inner+=f'<div style="position:absolute;inset:0;border:2px dashed rgba(255,255,255,.5);border-radius:8px;color:#fff;font:11px sans-serif;display:flex;align-items:center;justify-content:center;text-align:center">3D-held<br>{n.get("card","")}</div>'
    if c=='TextLabel':
        sk=[k for k in kids if k['c']=='UIStroke']
        sh=''
        if sk:
            t=sk[0]['th']; col=rgba(sk[0]['sc'])
            sh='text-shadow:'+','.join(f'{dx*t:.2f}px {dy*t:.2f}px 0 {col}' for dx,dy in [(-1,-1),(1,-1),(-1,1),(1,1),(0,-1),(0,1),(-1,0),(1,0)])+';'
        fam="'Fredoka',sans-serif" if 'Fredoka' in n['font'] else "'Arial Black',sans-serif"
        ja={'Left':'flex-start','Right':'flex-end'}.get(n['xa'].split('.')[-1],'center')
        va={'Top':'flex-start','Bottom':'flex-end'}.get(n['ya'].split('.')[-1],'center')
        ta={'Left':'left','Right':'right'}.get(n['xa'].split('.')[-1],'center')
        ws='normal' if n['wrap']=='true' or n['wrap'] is True else 'nowrap'
        import html as H_
        inner+=f'<div style="position:absolute;inset:0;display:flex;justify-content:{ja};align-items:{va};text-align:{ta};font-family:{fam};font-weight:700;font-size:{n["ts"]}px;line-height:1.05;color:{rgba(n["tc"])};white-space:{ws};{sh}">{H_.escape(n["text"])}</div>'
    if c in('Frame','TextButton') or (c=='ImageLabel' and not n.get('img')):
        a=1-n['bgt']
        if c=='TextButton' and n.get('n')!='Dim': a=0
        if a>0.003:
            st.append('background:'+(gradient(grad[0],n['bg'],a) if grad else rgba(n['bg'],a)))
    if radius: st.append(radius)
    if n.get('clip'): st.append('overflow:hidden')
    order=[k for k in kids if k['c'] in('Frame','ImageLabel','TextButton','ViewportFrame','TextLabel')]
    order=sorted(order,key=lambda k:k['z'])
    for k in order: inner+=node(k,w,h)
    return f'<div data-n="{n["n"]}" style="{";".join(st)}">{inner}</div>'
tree=json.load(open(f'{OUT}/tree_{scen}.json'))
W,H=tree['size'][1],tree['size'][3]
html=f'<!doctype html><html><body style="margin:0;background:#000"><div style="position:relative;width:{W}px;height:{H}px;overflow:hidden">{node(tree,W,H)}</div></body></html>'
open(f'{OUT}/sim_{scen}.html','w').write(html)
