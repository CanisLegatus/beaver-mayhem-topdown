shader_type canvas_item;
render_mode unshaded;

// Authored reference coordinates, in pixels (1870 x 841). One art texture,
// a single canvas pass, and no render targets/particles/CPU animation nodes.
const vec2 P = vec2(1870.0, 841.0);
float ellipse(vec2 p, vec2 c, vec2 r) {
	return 1.0 - smoothstep(0.52, 1.0, length((p-c)/r));
}
float box_mask(vec2 p, vec2 a, vec2 b, float edge) {
	vec2 d=min(p-a,b-p);
	return smoothstep(0.0,edge,min(d.x,d.y));
}
float hash(float n) {
	return fract(sin(n*127.1+19.3)*43758.5453);
}
void fragment() {
	vec2 p = UV*P;
	vec2 q = p;
	// Gentle, bounded folds. Keep the eye/face, sill, and lamp still.
	float ear = ellipse(p,vec2(1036.0,247.0),vec2(59.0,53.0));
	float twitch = pow(max(0.0,sin(TIME*0.78+0.9)),18.0)*sin(TIME*11.0);
	q += vec2(3.2,-2.5)*ear*twitch;

	// The helmet and face slowly rise and settle behind the fixed wooden
	// sill. The tapered mask protects the far glass and both window edges.
	float peek = ellipse(p,vec2(865.0,307.0),vec2(143.0,108.0))
		*(1.0-smoothstep(368.0,387.0,p.y));
	q.y += peek*(0.5+0.5*sin(TIME*1.35-0.7))*12.0;

	// The real painted steam plume forms the underlying shape. A little
	// moving refraction carries it upwards, with breathing-shaped wisps.
	float vapor = ellipse(p,vec2(904.0,480.0),vec2(39.0,51.0));
	q.x += vapor*sin(p.y*.075+TIME*2.8)*4.0;
	q.y += vapor*sin(p.x*.095+TIME*2.1)*3.0;
	vec3 rgb = texture(TEXTURE,clamp(q/P,vec2(0.0),vec2(1.0))).rgb;
	float plume=exp(-pow((p.x-904.0-8.0*sin(p.y*.061+TIME*1.8))/13.0,2.0));
	float rise=0.5+0.5*sin(p.y*.115+TIME*4.1);
	rgb += vapor*plume*rise*vec3(.035,.028,.022);

	// Sliding glass droplets: a few narrow individual columns with a
	// different phase/speed, clipped to real glass and away from silhouettes.
	float glass_a=box_mask(p,vec2(689.0,0.0),vec2(1111.0,381.0),8.0);
	glass_a*=1.0-box_mask(p,vec2(680.0,0.0),vec2(777.0,166.0),8.0);
	glass_a*=1.0-box_mask(p,vec2(728.0,215.0),vec2(994.0,396.0),8.0);
	float glass_b=box_mask(p,vec2(1164.0,0.0),vec2(1642.0,392.0),8.0);
	glass_b*=1.0-box_mask(p,vec2(1157.0,98.0),vec2(1259.0,394.0),9.0);
	glass_b*=1.0-box_mask(p,vec2(1158.0,207.0),vec2(1307.0,394.0),9.0);
	glass_b*=1.0-box_mask(p,vec2(1158.0,341.0),vec2(1384.0,395.0),9.0);
	glass_b*=1.0-ellipse(p,vec2(1450.0,276.0),vec2(162.0,72.0));
	float glass=max(glass_a,glass_b);
	if (glass>0.001) {
		float col=floor(p.x/24.0);
		float cx=col*24.0+4.0+hash(col)*15.0;
		float y=mod(TIME*(26.0+22.0*hash(col+4.0))+hash(col+27.0)*340.0,340.0);
		float dy=mod(y-p.y+340.0,340.0);
		float dx=abs(p.x-cx-.6*sin(p.y*.043));
		float drop=(1.0-smoothstep(.35,2.2,dx))*exp(-dy*.097)
			*(1.0-smoothstep(24.0,39.0,dy));
		rgb+=glass*drop*vec3(.10,.18,.23);
	}
	float green=ellipse(p,vec2(1789.0,133.0),vec2(17.0,17.0));
	float red=ellipse(p,vec2(1790.0,174.0),vec2(17.0,17.0));
	float flicker_g=.88+.12*sin(TIME*3.1)+.07*sin(TIME*12.7);
	float flicker_r=.84+.16*sin(TIME*2.2+1.1)+.07*sin(TIME*9.3);
	rgb *= 1.0 + green*(flicker_g-1.0)+red*(flicker_r-1.0);

	// Gradient only in the integrated footer; the middle artwork is not
	// dimmed, independently of the current in-game weather or power.
	rgb *= 1.0 - .88*smoothstep(.76,1.0,UV.y);
	COLOR=vec4(clamp(rgb,0.0,1.0),1.0);
}
