/* Rebuild with Node and npm astronomy-engine@2.1.19 (MIT).
 * Emit observer directions in world coordinates: east X, up Y, north -Z.
 */
const A = require(process.argv[2] || "astronomy-engine");
const observer = new A.Observer(55.8, 38.0, 140);
const start = new Date(process.argv[3] || "2026-05-02T17:00:00Z");
const vector = v => [-v.y,v.z,-v.x];
const row = i => {
 const date = new Date(start.getTime()+i*300000);
 const time = A.MakeTime(date);
 const r = A.Rotation_EQJ_HOR(time,observer);
 const eqjToLocal = [[1,0,0],[0,1,0],[0,0,1]].map(([x,y,z])=>vector(A.RotateVector(r,new A.Vector(x,y,z,time))));
 const body = b => {
  const eq = A.Equator(b,time,observer,false,true);
  return [vector(A.RotateVector(r,eq.vec)),eq.dist];
 };
 const [sun,sd]=body(A.Body.Sun), [moon,md]=body(A.Body.Moon);
 const norm = a => { const l=Math.hypot(...a); return a.map(x=>x/l); };
 return [norm(sun),norm(moon),eqjToLocal,A.Illumination(A.Body.Moon,time).phase_fraction,
         Math.asin(695700/(sd*149597870.7)), Math.asin(1737.4/(md*149597870.7))];
};
console.log(JSON.stringify(Array.from({length:157},(_,i)=>row(i))));
