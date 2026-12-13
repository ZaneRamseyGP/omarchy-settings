#version 440
// Adapted from Omarchy Control Center's unfurl.frag (MIT).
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
    vec2 viewport;
    float pixelScale;
    float vertical;
    vec4 optics;
    vec4 domain;
    float angle;
    float softness;
    float flow;
    vec4 shape;
    vec4 gleam;
} u;
layout(binding = 1) uniform sampler2D paper;

float bell(float x) { return exp(-x*x); }

vec2 project(vec2 point) {
    // Qt can batch vertices in window space. Use physical fragment
    // coordinates for the shared wallpaper and logical pixels for the lens.
    vec2 uv=gl_FragCoord.xy/(u.pixelScale*u.viewport)-.5;
    uv.y*=u.vertical;
    uv+=(point-qt_TexCoord0*u.extent)/u.viewport;
    if (u.domain.z>0.) uv=(u.domain.xy+point)/u.domain.zw-.5;
    return clamp(.5+uv*u.crop,.001,.999);
}

vec3 chroma(vec3 c) {
    float y=dot(c,vec3(.2126,.7152,.0722));
    return clamp(mix(vec3(y),c,u.optics.w),0.,1.);
}

void main() {
    vec2 pos=qt_TexCoord0*u.extent;
    vec2 p=pos-.5*u.extent;
    vec2 q=abs(p)-.5*u.extent+u.radius;
    vec2 arc=max(q,vec2(0.));
    float d=u.radius-length(arc)-min(max(q.x,q.y),0.);
    if (d < -.55) { fragColor=vec4(0.); return; }

    float depth=u.intensity;
    float light=u.lightMode;
    float preview=step(.5,u.domain.z);
    vec2 key=-vec2(cos(u.angle),sin(u.angle));
    vec2 delta=u.lamp-pos;
    vec2 gaze=u.shape.w*u.proximity*clamp((u.lamp/u.extent-.5)*2.,-1.,1.);
    float spot=u.shape.w*u.proximity*exp(-length(delta)/118.);
    float power=u.optics.y*(.55+.45*depth);
    // A shallow convex face magnifies the wallpaper slightly. Blur belongs
    // to the glass, so the background retains detail between the cards.
    vec2 face=pos+power*(-p*.038*u.shape.z+gaze*5.-vec2(u.flow*10.,0.));
    vec2 uv=project(face);
    float blur=u.softness*6.15;
    vec3 image=chroma(texture(paper,uv,blur).rgb);
    // Compress only bright detail under pale text (and dark detail under
    // dark text). The exposed rim and the editor sample keep full contrast.
    float luma=dot(image,vec3(.2126,.7152,.0722));
    float protect=smoothstep(.21,.94,mix(luma,1.-luma,light));
    image=mix(image,vec3(light),protect*.60*(1.-preview));
    vec3 tint=u.tint.rgb/max(.001,u.tint.a);
    float clear=1.-u.tint.a;
    float transmission=clear*mix(.76,.63,light)*mix(1.,1.40,preview);
    vec3 glass=mix(tint,image,transmission*u.ready);
    float wash=.5+dot(key,qt_TexCoord0-.5)*.64;
    float illumination=(wash*wash*.064+.043*spot)*u.optics.z;
    glass=mix(glass,u.gleam.rgb,illumination*mix(1.,4.,light));
    float alpha=mix(.96,.86,clear);

    // The rim is a section through a rounded lens. Its normal turns from
    // horizontal to vertical, bending the wallpaper back under the lip.
    float width=min(min(u.extent.x,u.extent.y)*.38,
                    min(u.radius*.94,mix(6.,23.,depth)*(.22+.78*u.shape.x))*(1.+.16*u.pressure));
    if (d < width && width>0.) {
        vec2 outward=sign(p)*(length(arc)>.001 ? normalize(arc) :
                           (q.x>q.y ? vec2(1.,0.) : vec2(0.,1.)));
        vec2 tangent=vec2(-outward.y,outward.x);
        float facing=dot(outward,key);
        float along=dot(tangent,delta);
        float glint=spot*bell(along/72.);
        float t=clamp(1.-d/width,0.,1.);
        float slope=.985*t*t;
        vec3 normal=vec3(outward*slope,sqrt(1.-slope*slope));
        vec3 ray=refract(vec3(0.,0.,-1.),normal,1./1.46);
        vec2 offset=ray.xy*width*(4.8+.92*glint+.75*u.pressure)+
                    tangent*t*t*(dot(gaze,tangent)*8.+u.flow*10.);
        vec2 bent=project(face+power*offset);
        // Cancel the extra mip bias at the fold where the sample direction
        // reverses. A thin spectral separation stays confined to the rim.
        float bias=mix(blur,-.6,smoothstep(.0,.82,t));
        vec3 scene=texture(paper,bent,bias).rgb;
        if (t>.35) {
            vec2 split=(bent-uv)*(.026*u.shape.y*smoothstep(.35,1.,t));
            scene.r=texture(paper,bent+split,bias).r;
            scene.b=texture(paper,bent-split,bias).b;
        }
        float edge=smoothstep(0.,.88,t);
        float reflection=(.17+.52*depth)*u.optics.x;
        float amount=u.ready*edge*min(.94,(reflection+.23*clear)*mix(1.,.83,light));
        glass=mix(glass,chroma(scene),amount);

        // Light reflected from the outer wall meets a softer return from
        // the opposite wall. Both move with the pointer and the contact.
        float rim=1.-smoothstep(.30,1.55,d);
        float shine=pow(abs(facing),5.);
        float focus=.5+.5*dot(outward,gaze);
        float lip=bell((d-2.5)/1.48);
        float caustic=bell((d-width*(.42-.11*focus)+.7*glint)/max(1.,.10*width));
        float arcLight=pow(max(0.,dot(normal,normalize(vec3(key+.48*gaze,.80)))),14.);
        float strength=mix(.40,1.,depth);
        float spec=rim*(.28+.64*shine+.12*facing+.75*glint)
                  +edge*(.032+.045*focus+.21*glint)
                  +caustic*(.025+.13*shine+.28*glint)+arcLight*.34;
        glass*=1.-strength*(.24*lip+.105*edge)*mix(1.,.60,light);
        glass=mix(glass,u.gleam.rgb,clamp(spec*strength*u.optics.z,0.,.98));
        glass*=1.-light*rim*(.17-.095*facing);
        alpha=mix(alpha,.99,edge);
    }
    alpha*=smoothstep(-.45,.55,d)*u.qt_Opacity;
    fragColor=vec4(glass*alpha,alpha);
}
