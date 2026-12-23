from sump import *
def window():
 for x in (-1.6,1.6):
  slab('sealed_concrete_pier',x,0,0,.81,.21,3.10,'concrete')
 slab('ballast_sill',0,0,0,2.42,.25,.83,'iron')
 slab('arch_spandrel',0,2.46,0,2.42,.25,.64,'metal')
 for x in (-1.19,0,1.19):
  slab('riveted_frame',x,.82,.16,.07,.17,1.67,'brass')
 for yy in (.82,2.44):
  slab('bronze_frame',0,yy,.17,2.44,.17,.07,'brass')
 for x in (-.6,.6):
  slab('safety_guard',x,.91,.20,.035,.086,1.45,'steel')
if __name__=='__main__':author('sump_window',window)
