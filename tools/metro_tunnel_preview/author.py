"""Sculta-authored 12m train bore modules. No transverse caps. Clearance 3.60m by 4.12m; rail bed below -1.60m. Hullyeah packs ornament; fixed continuous bore stays master."""
from pathlib import Path
import sys,os,math,importlib.util,subprocess
root=Path(__file__).resolve().parents[1]/'metro_passage_study'; stage=Path(os.environ['TUNNEL_STAGE']); out=Path(os.environ['TUNNEL_OUT']); out.mkdir(parents=True,exist_ok=True)
for style in ['beaver','redneck','spacex','outcast','neutral','track']:
 w=stage/style;w.mkdir(parents=True,exist_ok=True);os.environ['RUIN_STAGE']=str(w);os.environ['RUIN_OUT']=str(out)
 spec=importlib.util.spec_from_file_location('author',root/'neutral_ruins/author_ruins.py');k=importlib.util.module_from_spec(spec);spec.loader.exec_module(k)
 palette={'beaver':['36291e','675034','1b2820','ac6530','f2ae54'],'redneck':['363839','5d4940','262629','937254','f6b972'],'spacex':['1d2b37','3c5362','11171e','417e92','51d8f6'],'outcast':['29262d','51434e','141219','6f4350','d86639'],'neutral':['282b22','4e5042','2e2925','765a37','9caa78'],'track':['242a29','45494a','313331','7f8383','eee3b3']}[style]
 for name,col in zip(['concrete','tile','iron','metal','light'],palette): k.styles[name]=(col,.75,.32 if name=='metal' else .04)
 k.begin(style)
 if style=='track':
  k.along('ballast_bed',-6.02,6.02,[(-1.72,-3.66),(-1.54,-2.16),(-1.46,0),(-1.54,2.16),(-1.72,3.66)],'concrete',.07)
  for n in range(20):
   x=-5.85+n*.6;k.along('sleeper',x-.09,x+.09,[(-1.36,-1.13),(-1.29,-1.03),(-1.29,1.03),(-1.36,1.13)],'iron',.05)
  for z in (-.79,.79):
   k.along('rolled_rail',-6.02,6.02,[(-1.31,z-.09),(-1.29,z-.03),(-.78,z-.025),(-.76,z-.065),(-.695,z-.057),(-.68,z+.055),(-.76,z+.065),(-.78,z+.022),(-1.29,z+.03),(-1.31,z+.09)],'metal',.025)
 else:
  # Continuous calibrated structural shell; preserve at LOD. Side wall above floor and open portal on both ends.
  profile=[(-1.72,-3.60),(4.12,-3.60)]+[(4.12+.66*math.sin(math.pi*i/16),-3.60*math.cos(math.pi*i/16)) for i in range(1,16)]+[(4.12,3.60),(-1.72,3.60)]
  k.along('continuous_inner_vault',-6.025,6.025,profile,'concrete',.11)
  k.along('continuous_inner_vault_bed',-6.025,6.025,[(-1.75,-3.61),(-1.75,3.61)],'concrete',.075)
  for x in [-5.,-2.,1.,4.]:
   for sign in (-1,1):
    z=sign*3.48
    if style=='beaver':
     for y in [-.5,.20,.90,1.6,2.30,3.0]:
      # Split hewn logs with irregular bevel/chinking; ends overlap flush with the bore, no obstruction.
      k.along('hewn_log_panel',x-1.46,x+1.46,[(y-.22,z),(y-.13,z-sign*.11),(y+.15,z-sign*.11),(y+.24,z)],'tile',.09)
     k.rod('timber_root_rib',[(x,-1.48,z),(x+.11,1.4,z-sign*.10),(x-.08,3.65,z),(x,4.14,z-sign*.35)],'tile',.105)
     k.rod('torch_wrought_bracket',[(x,1.18,z),(x,1.31,z-sign*.16),(x,1.75,z-sign*.19)],'metal',.032)
     k.vessel('torch_bowl',x,1.57,z-sign*.19,[(0,.068),(.10,.126),(.14,.11)],'iron',sides=8)
     k.vessel('torch_amber_core',x,1.7,z-sign*.19,[(0,.09),(.11,.12),(.25,.065),(.39,.012)],'light',lean=.08,sides=7)
    elif style=='redneck':
     k.along('brick_course_face',x-1.46,x+1.46,[(.10,z),(1.60,z),(1.65,z-sign*.035),(1.72,z)],'tile',.04)
     for y in (.22,.56,.90,1.24):k.rod('mortar_joint',[(x-1.42,y,z-sign*.045),(x+1.42,y,z-sign*.045)],'iron',.015)
     k.rod('rivet_support',[(x,-1.48,z),(x,3.72,z),(x,4.13,z-sign*.40)],'metal',.072)
     k.along('caged_service_lamp',x-.36,x+.36,[(1.84,z-sign*.06),(1.90,z-sign*.18),(2.07,z-sign*.18),(2.12,z-sign*.07)],'light',.022)
     for dx in (-.30,-.10,.10,.30):k.rod('lamp_cage',[(x+dx,1.83,z-sign*.1),(x+dx,1.98,z-sign*.23),(x+dx,2.13,z-sign*.1)],'metal',.015)
    elif style=='spacex':
     k.along('pressure_skin_cassette',x-1.44,x+1.44,[(-.54,z),(1.78,z),(2.15,z-sign*.09),(3.62,z-sign*.09)],'tile',.04)
     for y in (.62,2.36):k.rod('cyan_continuous_guidance',[(x-1.42,y,z-sign*.105),(x+1.42,y,z-sign*.105)],'light',.026)
     k.along('cyan_vertical_pylon',x-.055,x+.055,[(.70,z-sign*.08),(2.24,z-sign*.08),(2.43,z-sign*.16)],'light',.025)
     k.rod('recessed_conduit',[(x-1.45,3.41,z-sign*.13),(x+1.45,3.41,z-sign*.13)],'metal',.03)
    elif style=='outcast':
     k.rod('ossuary_gothic_rib',[(x,-1.35,z),(x,2.66,z),(x-.08,3.45,z-sign*.14),(x,4.28,z-sign*.4)],'tile',.11)
     k.rod('iron_candelabra',[(x,1.15,z),(x,1.51,z-sign*.21),(x,1.89,z-sign*.18)],'metal',.032)
     for dx in (-.13,.13):
      k.vessel('votive_candle',x+dx,1.43,z-sign*.18,[(0,.046),(.19,.035)],'tile',sides=7)
      k.vessel('ember',x+dx,1.62,z-sign*.18,[(0,.018),(.055,.027),(.11,.003)],'light',sides=6)
     k.along('recessed_stone_apron',x-1.46,x+1.46,[(0,z),(1.05,z),(1.18,z-sign*.045)],'tile',.05)
    else:
     k.rod('broken_cast_rib',[(x,-1.4,z),(x+.05,1.8,z-sign*.05),(x-.08,3.62,z),(x,4.11,z-sign*.31)],'iron',.085)
     k.along('stained_crumbling_panel',x-1.42,x+1.42,[(.0,z),(1.3,z-sign*.035),(1.52,z),(3.1,z)],'tile',.038)
     k.rod('sagging_cable',[(x-1.4,3.65,z-sign*.05),(x-.3,3.43,z-sign*.15),(x+.5,3.18,z-sign*.18),(x+1.45,3.59,z-sign*.04)],'metal',.035)
     if x in (-5.,1.):k.along('failing_green_lamp',x-.25,x+.25,[(1.93,z-sign*.1),(2.04,z-sign*.16),(2.13,z-sign*.07)],'light',.015)
 k.finish()
 # Pack all individual watertight Sculta meshes into <=5 material surfaces using the project Hullyeah pass.
 spec=importlib.util.spec_from_file_location('finish',root/'neutral_ruins/finish.py');f=importlib.util.module_from_spec(spec);spec.loader.exec_module(f)
 for name,col in zip(['concrete','tile','iron','metal','light'],palette):f.C[name]=tuple(bytes.fromhex(col));f.texcache[name]=f.tex(name)
 f.hull.PROTECT+=('continuous_inner_vault','ballast_bed','rolled_rail','sleeper','hewn_log_panel','cyan_continuous_guidance','cyan_vertical_pylon','pressure_skin_cassette','torch_amber_core','ember','votive_candle','caged_service_lamp','failing_green_lamp')
 f.model(style,(w/(style+'_batches.txt')).read_text().splitlines())
 path=out/(style+'.glb'); doc,buf=f.hull.unpack(path.read_bytes())
 for m in doc['materials']:
  if m['name']=='light':m['emissiveFactor']=[i/255*.53 for i in bytes.fromhex(palette[-1])]
  else:m['pbrMetallicRoughness']['baseColorFactor']=[.30,.30,.30,1.]
 path.write_bytes(f.hull.encode(doc,buf))
