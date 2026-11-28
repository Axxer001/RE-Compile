shader_type spatial;
render_mode unshaded;
uniform float tip_sway_m=.48;
uniform float sway_speed=.72;
uniform bool vertex_snap=false;
varying float ring_cycle;
varying vec3 view_position;
varying float rank;
varying float facet;
void vertex(){
 vec3 pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
 // World-space origin stays fixed as the culm sways and differs across MultiMeshes.
 vec2 origin = MODEL_MATRIX[3].xz;
 vec3 seed = fract(origin.xyx * vec3(.1031, .1030, .0973));
 seed += dot(seed, seed.yzx + 33.33);
 float pitch_m = mix(.48, .60, fract((seed.x + seed.y) * seed.z));
 float phase = fract((seed.x + seed.z) * seed.y);
 ring_cycle = (pos.y - MODEL_MATRIX[3].y) / pitch_m + phase;
 rank=INSTANCE_CUSTOM.r;facet=dot(normalize(MODEL_NORMAL_MATRIX*NORMAL),normalize(vec3(.7,.15,.6)));
 vec3 sway=vec3(1.,0.,.25)*tip_sway_m*pow(clamp(VERTEX.y+.5,0.,1.),2.)*sin(TIME*sway_speed+dot(pos.xz,vec2(.12,.085)));
 VERTEX+=inverse(mat3(MODEL_MATRIX))*sway;
 view_position = (MODELVIEW_MATRIX * vec4(VERTEX, 1.)).xyz;
 vec4 clip = PROJECTION_MATRIX * vec4(view_position, 1.);
 if(vertex_snap && clip.w>.01){clip.xy=round(clip.xy/clip.w*180.)/180.*clip.w;}
 POSITION=clip;
}
void fragment(){
 vec3 body=mix(vec3(.025,.043,.035),vec3(.095,.13,.10),step(.18,facet));
 // One hard band per node. Widen to a pixel while resolved, then fade out.
 float cycles_per_pixel = fwidth(ring_cycle);
 float width_cycles = clamp(cycles_per_pixel, .045, .14);
 float from_node = abs(fract(ring_cycle + .5) - .5);
 float band = 1. - step(.5 * width_cycles, from_node);
 float resolved = 1. - smoothstep(.10, .22, cycles_per_pixel);
 float distance_m = length(view_position);
 float contrast = mix(.28, .09, smoothstep(8., 16., distance_m));
 contrast *= 1. - smoothstep(16., 25., distance_m);
 ALBEDO = body * (1. - contrast * band * resolved) * mix(1., .15, rank);
}
