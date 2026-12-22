extends RefCounted
## Low-cost static, invisible solids for major platform furnishings. The canopies and wall art do not claim floor space.
## Bounds are kept inside modeled furniture; a continuous strip towards the boarding line stays accessible.
const BOUNDS:={
	"neutral":[[-9.95,-6.73,15.23,16.04,.89],[-11.12,-10.65,15.28,15.63,.40],[-6.43,-5.95,15.28,15.62,.39],[-11.14,-10.67,53.35,53.76,.39],[-6.43,-5.96,53.35,53.76,.39]],
	"spacex":[[-6.58,-2.96,17.80,19.26,1.34],[-7.04,-4.53,49.38,50.70,1.59],[-8.75,-7.89,19.03,19.35,1.12]],
	"outcast":[[-6.66,-4.62,17.55,19.07,1.90],[-9.58,-7.16,18.52,19.26,.56],[-7.30,-3.50,49.96,50.84,.93]],
	"beaver":[[-6.58,-3.73,18.44,19.31,.73],[-5.48,-3.74,16.86,17.22,.47],[.48,2.48,52.19,52.55,.47],[-11.87,-11.11,15.38,15.96,.68]],
	"redneck":[[-6.43,-3.96,18.41,19.33,.80],[-6.99,-6.56,18.16,18.56,.38],[-11.06,-10.26,16.68,17.10,.46],[-11.28,-10.80,17.17,17.59,.35],[-9.36,-8.40,52.34,52.78,.42],[1.36,1.64,16.67,16.93,.53],[1.76,2.04,16.67,16.93,.53],[2.16,2.44,16.67,16.93,.53]]
}
const ROOM_ITEMS:={"neutral":[[6.84,7.58,3.13,3.56,.64],[6.38,6.70,3.14,3.54,.36]]}
static func add(f:Node3D,style:String)->void:
	for d:Array in ROOM_ITEMS.get(style,[]):
		var mid:=Vector3((d[0]+d[1])*.5,d[4]*.5,(d[2]+d[3])*.5)
		f.wall(mid,Vector3(d[1]-d[0],d[4],d[3]-d[2]))
	for d:Array in BOUNDS.get(style,[]):
		var mid:=Vector3((d[0]+d[1])*.5,-6.4+d[4]*.5,(d[2]+d[3])*.5)
		f.wall(mid,Vector3(d[1]-d[0],d[4],d[3]-d[2]))
