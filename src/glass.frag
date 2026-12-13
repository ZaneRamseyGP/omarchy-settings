#version 440
// Adapted from Omarchy Control Center's unfurl.frag (MIT).
// A settings panel is already open. Only its curved rim needs refraction.
layout(location = 0) in vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;
layout(std140, binding = 0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 extent;
    vec2 lamp;
    vec4 tint;
    float radius;
    float intensity;
    float ready;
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

    // Premultiplied Qt colors. The center lets the soft wallpaper show through.
    float alpha=u.tint.a;
    vec3 glass=u.tint.rgb/alpha;
    float wash=.026*(1.-qt_TexCoord0.y);
    glass=mix(glass,vec3(1.),wash);
    float width=mix(6.,15.,u.intensity);
    if (d < width) {
        vec2 outward=sign(p)*(length(arc)>.001 ? normalize(arc) :
                           (q.x>q.y ? vec2(1.,0.) : vec2(0.,1.)));
        float edge=1.-smoothstep(0.,width,d);
        float slope=.96*pow(edge,1.75);
        vec3 normal=vec3(outward*slope,sqrt(1.-slope*slope));
        vec3 ray=refract(vec3(0.,0.,-1.),normal,1./1.48);
        vec2 lens=pos+ray.xy*width*4.-.016*p;
        vec3 sampleColor=texture(paper,clamp(lens/u.extent,.001,.999)).rgb;
        float luma=dot(sampleColor,vec3(.2126,.7152,.0722));
        vec3 reflection=mix(vec3(luma),sampleColor,.21);
        glass=mix(glass,reflection,edge*u.ready*mix(.18,.54,u.intensity));
        vec2 delta=u.lamp-pos;
        float proximity=exp(-length(delta)*.008);
        vec3 key=normalize(vec3(delta,84.));
        float spot=pow(max(0.,dot(normal,normalize(key+vec3(0.,0.,1.)))),19.);
        float facing=dot(outward,vec2(-.52,-.854));
        float corner=pow(abs(facing),5.);
        float rim=1.-smoothstep(.25,1.65,d);
        float reflected=bell(dot(vec2(-outward.y,outward.x),delta)/99.);
        float gloss=.18+.81*corner+.39*proximity+.095*facing+.28*reflected;
        // Small cards share the same rim, with less reflected light so a
        // full grid of them does not compete with the icons or labels.
        gloss*=mix(.26,1.,u.intensity);
        float depth=d*15./width;
        float caustic=bell((depth-5.2+1.8*reflected)/1.15)*(.032+.14*reflected+.11*corner);
        float groove=bell((depth-2.35)/1.14);
        float lip=bell((depth-3.8)/2.6);
        float inner=bell((depth-9.)/5.);
        float white=rim*gloss+caustic+lip*(.018+.14*corner+.34*spot*proximity);
        glass*=1.-inner*.13-groove*.29-lip*.045;
        glass=mix(glass,vec3(1.),clamp(white,0.,.98));
        alpha=mix(alpha-.25*edge,.98,clamp(rim*gloss+lip*.14,0.,1.));
    }
    alpha*=smoothstep(-.4,.45,d)*u.qt_Opacity;
    fragColor=vec4(glass*alpha,alpha);
}
