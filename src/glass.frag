#version 440
// Adapted from Omarchy Control Center's unfurl.frag (MIT).
// The flat center transmits the backdrop. Only the curved rim refracts it.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 crop;
    vec2 extent;
    vec2 lamp;
    vec4 tint;
    float radius;
    float intensity;
    float ready;
    float lightMode;
    float proximity;
    float pressure;
    float vertical;
    vec4 optics;
    vec4 domain;
    float angle;
} u;
layout(binding = 1) uniform sampler2D paper;

float bell(float x) { return exp(-x*x); }

void main() {
    vec2 pos = qt_TexCoord0*u.extent;
    vec2 p = pos-.5*u.extent;
    vec2 q = abs(p)-.5*u.extent+u.radius;
    vec2 arc = max(q,vec2(0.));
    float d = u.radius-length(arc)-min(max(q.x,q.y),0.);
    if (d < -.6) { fragColor=vec4(0.); return; }

    // Qt colors are premultiplied. A shallow wash across the face lets the
    // upper edge catch more light without tinting labels or images.
    float alpha=u.tint.a;
    vec3 glass=u.tint.rgb/max(alpha,.001);
    float wash=1.-dot(qt_TexCoord0,vec2(.24,.76));
    float light=u.lightMode;
    glass=mix(glass,vec3(1.),mix(.036*wash*wash,.12+.60*wash*wash,light));
    float depth=u.intensity*(1.-.28*u.pressure);
    float width=min(.36*u.extent.y,mix(4.,13.,depth));
    if (d < width) {
        vec2 outward=sign(p)*(length(arc)>.001 ? normalize(arc) :
                           (q.x>q.y ? vec2(1.,0.) : vec2(0.,1.)));
        float edge=1.-smoothstep(0.,width,d);
        float slope=.93*edge*edge;
        vec3 normal=vec3(outward*slope,sqrt(1.-slope*slope));
        vec3 ray=refract(vec3(0.,0.,-1.),normal,1./1.48);
        // Project into the window, so neighboring cards refract adjacent
        // parts of the same wallpaper, even during a scroll or resize.
        vec2 lens=pos+ray.xy*width*3.6*u.optics.y;
        vec4 clip=u.qt_Matrix*vec4(lens,0.,1.);
        vec2 uv=.5+.5*(clip.xy/clip.w)*vec2(1.,u.vertical);
        if (u.domain.z>0.) uv=(u.domain.xy+lens)/u.domain.zw;
        uv=.5+(uv-.5)*u.crop;
        vec3 sampleColor=texture(paper,clamp(uv,.001,.999),1.4).rgb;
        float luma=dot(sampleColor,vec3(.2126,.7152,.0722));
        vec3 reflection=mix(vec3(luma),sampleColor,.48*u.optics.w);
        float transmission=mix(.14,.49,depth)*mix(1.,.34,light);
        glass=mix(glass,reflection,min(.94,edge*u.ready*transmission*u.optics.x));

        // A fixed, soft key light unifies the panes. The second reflection
        // only appears near the pointer, and decays before the far side.
        float facing=dot(outward,-vec2(cos(u.angle),sin(u.angle)));
        float corner=pow(abs(facing),6.);
        vec2 delta=u.lamp-pos;
        float spot=u.proximity*exp(-length(delta)*.012);
        float glint=spot*bell(dot(vec2(-outward.y,outward.x),delta)/58.);
        float gloss=(.18+.52*corner+.11*facing)*mix(.47,1.,depth)+.42*glint;
        float rim=1.-smoothstep(.32,1.38,d);
        float lip=bell((d-1.9)/.96);
        float caustic=bell((d-3.4+.9*glint)/1.15)*(.15*glint+.075*corner);
        float shadow=(.11*edge+.16*lip)*mix(.55,1.,depth);
        // Pale themes need a much weaker inner shadow and a fine outer
        // contour. A full dark bevel reads as a recessed control.
        glass*=1.-shadow*mix(1.,.15,light);
        float shine=rim*gloss+edge*(caustic+.035*corner+.057*spot);
        glass=mix(glass,vec3(1.),min(.93,(shine+light*edge*.58)*u.optics.z));
        glass*=1.-light*rim*(.13-.11*facing);
        alpha=mix(alpha-.13*edge,.985,rim*clamp(gloss+light*.6,0.,1.));
    }
    alpha*=smoothstep(-.45,.55,d)*u.qt_Opacity;
    fragColor=vec4(glass*alpha,alpha);
}
