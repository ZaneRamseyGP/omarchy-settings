#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 extent;
    float fraction;
    float pressure;
    float velocity;
    float lightMode;
    float quiet;
} u;
float bell(float x) { return exp(-x*x); }
float capsule(vec2 p, float run, float r) {
    p.x-=clamp(p.x,-run,run);
    return r-length(p);
}
// The same surface is evaluated both directly and along the ray through
// the curved glass. Coordinates are in logical pixels relative to the value.
vec4 surface(vec2 p, float boundary, float depth, float flow, float press) {
    float y=clamp(p.y/13.,-1.,1.);
    // At the walls the liquid clings to the track. Toward the center
    // it can surge forward or curl back through the moving optical cap.
    float arch=sqrt(max(0.,1.-y*y));
    float face=boundary-p.x+8.58*(arch-.42)
               +flow*arch*(6.-11.*y*y);
    float softness=.55+.8*press;
    float filled=smoothstep(-softness,softness,face);
    float bevel=1.-smoothstep(0.,4.8,depth);
    float lip=1.-smoothstep(.15,1.25,depth);
    vec3 dark=mix(vec3(.064,.064,.077),vec3(.58,.58,.61),u.lightMode);
    vec3 pearl=mix(vec3(.87,.87,.89),vec3(.23,.23,.26),u.lightMode);
    vec3 trough=dark+vec3(.025*y+bevel*(.07-.12*y)+lip*(.2-.09*y));
    vec3 fluid=pearl+vec3(-.055*y-.19*bevel+.26*lip+.083*bell((y+.64)/.18));
    fluid+=vec3(.038*bell((face-7.)/8.5)-.076*bell((face-1.8)/2.8));
    fluid=mix(fluid,trough,.35*u.quiet);
    vec3 color=mix(trough,fluid,filled);
    color=mix(color,vec3(1.),.34*bell((face-.35)/.94));
    float grip=1.-smoothstep(.48,1.36,length(vec2(p.x,max(0.,abs(p.y)-4.2))));
    float mark=mix(.96,.14,smoothstep(-2.,2.,boundary+4.97));
    color=mix(color,vec3(mix(mark,1.-mark,u.lightMode)),grip*.48*(1.-press));
    float a=mix(.35+.44*bevel,.83+.12*lip,filled);
    return vec4(color*a,a);
}
void main() {
    // Scale the optics from the 26 px Overview track to compact rows.
    vec2 sz=u.extent*(26./max(1.,u.extent.y));
    vec2 uv=(qt_TexCoord0-.5)*sz;
    float r=sz.y*.5, limit=sz.x*.5-r;
    float depth=capsule(uv,limit,r);
    if(depth<-.5) { fragColor=vec4(0.); return; }
    float t=clamp(u.fraction,0.,1.);
    float mid=mix(-limit+2.,limit-2.,t);
    vec2 p=uv-vec2(mid,0.);
    float boundary=(r+7.)*smoothstep(.925,1.,t)-(r+12.)*(1.-smoothstep(0.,.075,t));
    float press=clamp(u.pressure,0.,1.);
    float flow=clamp(u.velocity,-1.,1.)*press;
    vec4 result=surface(p,boundary,depth,flow,press);
    // Surface tension holds the leading edge under the pointer while the
    // trailing side draws out. Constrain both ends to the existing track.
    if (abs(p.x)<50.) {
        float cap=2.+7.*press;
        float left=max(-limit-mid,-cap-15.*max(flow,0.)-2.*min(flow,0.));
        float right=min(limit-mid,cap+15.*max(-flow,0.)-2.*max(flow,0.));
        float h=r-.44-.44*flow*flow;
        vec2 q=vec2(p.x-clamp(p.x,left,right),p.y);
        float d=h-length(q);
        vec2 radial=q/max(length(q),.001);
        float rim=1.-smoothstep(0.,h*.69,d);
        vec2 grad=radial*(.945*rim)+.085*vec2((p.x-.5*(right+left))/22.,p.y/h);
        vec3 n=normalize(vec3(grad,sqrt(max(.015,1.-dot(grad,grad)))));
        vec3 ray=refract(vec3(0.,0.,-1.),n,1./1.49);
        // Fold the track back into the rim. The curved interface moves
        // through the lens when direction reverses, even at a fixed value.
        vec2 samplePos=p+ray.xy*23.-p*vec2(.1,.17);
        samplePos.x+=flow*(6.6+ray.y*ray.y*19.)+press*(5.-.028*p.y*p.y);
        samplePos=mix(samplePos,p,.72*smoothstep(h-3.6,h,abs(p.y)));
        float sampleDepth=capsule(samplePos+vec2(mid,0.),limit,r);
        vec4 glass=surface(samplePos,boundary,sampleDepth,flow,1.);
        // Light transmitted around the side of the lens is returned
        // at the opposite wall, picking up the local fill as it moves.
        vec2 opposite=p-vec2(1.63*q.x+12.*rim,1.6*q.y);
        vec4 reflection=surface(opposite,boundary,depth,flow,1.);
        glass=mix(glass,reflection,.48*rim+.12*bell((d-4.)/2.));
        float edge=1.-smoothstep(.12,1.15,d);
        float top=pow(max(0.,dot(n,normalize(vec3(-.42-flow*.64,-.80,.72)))),16.);
        float base=pow(max(0.,dot(n,normalize(vec3(.54-flow*.48,.77,.51)))),18.);
        float fresnel=pow(1.-n.z,2.);
        float glint=abs(dot(radial,normalize(vec2(-.64-flow*.55,-1.))));
        // Thin rim, recessed sidewall and an opposing reflection. All
        // reflections stay attached to the lens and travel with the glass.
        // A dim return from the opposite side wraps the lower edge.
        float bend=bell((d-2.6-.8*radial.x*flow)/.88);
        float light=.052+.025*rim+.58*top+.46*base+.19*fresnel
              +edge*(.17+.64*glint)+.26*glint*bend;
        float shade=.24*bell((d-1.65)/1.18)+.085*rim;
        glass=mix(glass,vec4(.18,.18,.2,.52),.15+.09*p.y/h);
        glass=mix(glass,vec4(0.,0.,0.,1.),shade);
        glass=mix(glass,vec4(1.),clamp(light,0.,1.));
        vec4 shadow=mix(result,vec4(0.,0.,0.,1.),.26*bell((d+.8)/2.3));
        result=mix(result,mix(shadow,glass,smoothstep(-.45,.45,d)),.64+.36*press);
    }
    fragColor=clamp(result,0.,1.)*(u.qt_Opacity*smoothstep(-.4,.5,depth));
}
