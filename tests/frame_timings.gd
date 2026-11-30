extends RefCounted

var totals={}
var counts={}
var peaks={}
var frames=0

func reset():
 totals.clear()
 counts.clear()
 peaks.clear()
 frames=0

func record(label:String,started:int):
 var cost=Time.get_ticks_usec()-started
 totals[label]=totals.get(label,0)+cost
 counts[label]=counts.get(label,0)+1
 peaks[label]=maxi(peaks.get(label,0),cost)

func report():
 for label in totals:
  print("SUBSYSTEM ",label," ms_per_frame=",snappedf(totals[label]/maxf(1.0,frames)/1000.0,.001),
   " peak_ms=",peaks[label]/1000.0," calls=",counts[label])
