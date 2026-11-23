extends RefCounted
const BLIND_DURATION=1.5
const BLIND_VISION=185.0
var blind=0.0

func apply_blind():blind=BLIND_DURATION
func advance(dt:float):blind=maxf(0,blind-dt)
