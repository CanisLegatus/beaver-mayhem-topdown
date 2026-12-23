def tool(name):
 # Per-piece tapered forged handles, bolster and rivets. Material changes never mask a primitive tool head.
 rod('polished_tapered_handle',[(-.143,0,0),(-.132,.003,0),(-.105,.004,0),(-.05,.001,0),(-.010,0,0)],'walnut',.011 if name not in ('knife','ladle') else .015)
 for x in (-.122,-.048):lathe('flush_rivet',x,.009,0,[(0,.0036),(.003,.0039)],'brass',10)
 rod('neck_ferrule',[(-.013,.001,0),(.002,.001,0)],'steel',.012)
 if name=='knife':
  rows=[[(x,.0005,z0),(x,.004,(z0+z1)*.5),(x,.001,z1)] for x,z0,z1 in [(.001,-.017,.022),(.028,-.021,.024),(.084,-.019,.026),(.127,-.013,.021),(.158,.007,.015)]]
  k.sheet('ground_leaf_blade',rows,'steel',.0018)
 elif name=='whisk':
  for j in range(6):
   a=j*pi/6
   pts=[(x,r*cos(a),r*sin(a)) for x,r in [(-.001,.005),(.028,.014),(.073,.033),(.111,.032),(.146,.016),(.154,0),(.146,-.016),(.111,-.032),(.073,-.033),(.028,-.014),(-.001,-.005)]]
   rod('balloon_wire',pts,'steel',.0011)
 elif name=='fork':
  k.sheet('fork_palm', [[(x,.001,z),(x,.001,-z)] for x,z in [(0,.006),(.071,.006),(.096,.022),(.111,.023)]],'steel',.0036)
  for i in range(4):
   z=(i-1.5)*.0117;rod('forged_tine',[(.104,.001,z),(.120,.002,z),(.142,.006,z),(.160,.008,z)],'steel',.0021)
 elif name=='spatula':
  for sign in (-1,1):
   k.sheet('maple_turner_face', [[(x,h+.002*sign,z),(x,h+.002*sign,-z)] for x,z,h in [(0,.009,0),(.048,.011,.002),(.077,.023,.005),(.140,.037,.006),(.16,.034,.004)]],'honey',.002)
 else:
  rod('forged_shank',[(0,0,0),(.044,.002,0),(.077,.006,0)],'steel',.0053)
  radius=.040 if name=='ladle' else .028;depth=.023 if name=='ladle' else .009
  for i in range(0,24,4):
   k.sheet('dished_serving_bowl',[[(.116+.048*r*cos(t*pi/12),.007-depth*(1-r*r),radius*r*sin(t*pi/12)) for t in range(i,i+5)] for r in (.025,.32,.72,1.)],'steel',.0018)
def board():
 profile('end_grain_chopping_board',0,-.021,0,[(0,.413,.285,.031),(.005,.46,.33,.041),(.034,.457,.328,.04),(.042,.442,.316,.044)],'honey')
 for j in range(5):slab('endgrain_inlay',-.16+j*.078,.0205,0,.007,.277,.001,'walnut',.0006)
 for i in range(6):rod('knife_score',[(.01+i*.011,.022,-.073),(.055+i*.01,.022,-.02)],'walnut',.0008)
def scales():
 profile('weighing_case',0,-.036,0,[(0,.436,.342,.034),(.012,.471,.378,.037),(.048,.468,.376,.04),(.067,.443,.357,.037)],'ink')
 profile('stainless_weighing_tray',0,.032,-.039,[(0,.36,.225,.016),(.009,.405,.259,.025),(.018,.403,.256,.024),(.024,.394,.245,.023)],'steel')
 slab('lcd_window',-.035,.035,.134,.144,.063,.008,'ebony',.005)
 for x in (.094,.142):lathe('soft_touch_button',x,.037,.134,[(0,.017),(.006,.017),(.009,.014)],'cream',12)
def coldrack():
 for h in (.41,.89,1.37):
  for i in range(12):rod('refrigerator_wire_shelf',[(-.447+i*.081,h,-.349),(-.447+i*.081,h,.343)],'steel',.005)
  for z in (-.35,.04,.348):rod('rack_stiffener',[(-.46,h-.007,z),(.46,h-.007,z)],'steel',.008)
  profile('shelf_drip_edge',0,h-.021,.36,[(0,.925,.031,.009),(.009,.934,.042,.011),(.032,.93,.039,.011)],'ivory')
def recipe():
 book(0,-.026,0,.296,.214,.046,'wine')
 for s in (-1,1):
  k.sheet('thumbed_recipe_pages',[[ (s*x,h,z) for z in (-.093,.092)] for x,h in [(.003,.032),(.022,.037),(.089,.035),(.138,.025)]],'cream',.004)
  for j in range(5):rod('recipe_handwriting',[(s*.027,.04,-.05+j*.022),(s*.058,.039,-.049+j*.022),(s*(.121-.01*(j%3)),.035,-.05+j*.022)],'ink',.001)
for name in ['knife','whisk','ladle','spatula','fork','spoon']:models['utensil_'+name]=lambda name=name:tool(name)
models.update({'cutting_board':board,'weighing_scale':scales,'fridge_inside':coldrack,'recipe_folio':recipe})
