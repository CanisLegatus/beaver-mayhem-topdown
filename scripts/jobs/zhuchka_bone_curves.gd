extends RefCounted
## BoneDry 0.2.0 idle clip; generated with bake_zhuchka_breath.py.
const BREATH: Array[float] = [
 0.000000, 0.195091, 0.382682, 0.555572, 0.707108, 0.831469, 0.923881, 0.980785,
 1.000000, 0.980785, 0.923881, 0.831469, 0.707108, 0.555572, 0.382682, 0.195091,
 0.000000, -0.195091, -0.382682, -0.555572, -0.707108, -0.831469, -0.923881, -0.980785,
 -1.000000, -0.980785, -0.923881, -0.831469, -0.707108, -0.555572, -0.382682, -0.195091,
]
static func breath(cycle:float)->float:
 var step:=fposmod(cycle,1.)*BREATH.size()
 var i:=floori(step)
 return lerpf(BREATH[i],BREATH[(i+1)%BREATH.size()],step-i)
