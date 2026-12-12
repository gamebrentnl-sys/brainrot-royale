import re,sys,glob,os
here=os.path.dirname(os.path.abspath(__file__))
repo=os.path.normpath(here+'/../../src')+'/'
OUT=os.environ.get('UI_SIM_OUT','/tmp/ui_sim')
os.makedirs(OUT,exist_ok=True)
scen=sys.argv[1]; H=sys.argv[2]
out=[open(here+'/mock.luau').read().replace('\nreturn MODULES\n','\n')]
stubs={'client/Audio','client/CharacterModels','client/Petals','client/ProfileClient'}
card=scen.startswith('card')
client='Hud HudAtlas LobbyAtlas RewardAtlas MenuAtlas EmoteAtlas AnimeAtlas Theme Chunky '
client+='UIAssets UIKit LobbyArt CardPopup' if card else 'HomeScreen'
want=['client/'+n for n in client.split()]
want+=['shared/'+os.path.basename(f)[:-5] for f in glob.glob(repo+'shared/*.luau')]
for m in want:
    src=open(repo+m+'.luau').read()
    src=re.sub(r'\brequire\(','REQUIRE(',src)
    src=re.sub(r'(?m)^export type','type',src)
    out.append(f'MODULES["{m}"] = function(script)\n{src}\nend\n')
out.append(open(here+'/stubs.luau').read())
out.append(f'SCREEN_H = {H}\n'+open(here+f'/scen_{scen}.luau').read())
out.append(open(here+('/driver_card.luau' if card else '/driver.luau')).read())
out.append(open(here+'/dump.luau').read())
open(f'{OUT}/bundle_{scen}.luau','w').write('\n'.join(out))
