#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec4 foreground;
    vec4 activeFill;
    vec4 activeInk;
    vec2 touch;
    float amount;
    float pressure;
    float hover;
    float rebound;
} u;
layout(binding=1) uniform sampler2D source;
float bell(float x) { return exp(-x*x); }
void main() {
    vec2 p=qt_TexCoord0*2.-1.;
    float a=clamp(u.amount,0.,1.);
    float press=clamp(u.pressure,0.,1.);
    float moving=4.*a*(1.-a);
    vec2 axis=normalize(vec2(.001,1.)+vec2(.95*u.touch.x,.63*u.touch.y));
    vec2 crossAxis=vec2(axis.y,-axis.x);
    // A pressed drop yields toward the contact and springs back, without
    // shifting the hit box. The center is unchanged once the drop settles.
    float deformation=.052*press-.042*moving-.026*u.rebound;
    vec2 v=p-.055*u.touch*press;
    v+=deformation*(2.*dot(v,axis)*axis-v);
    float d=length(v);
    float mask=1.-smoothstep(.954,1.,d);
    if(mask<=0.) { fragColor=vec4(0.);return; }
    vec2 radial=v/max(d,.001);
    float rim=smoothstep(.55,1.,d);
    float lift=clamp(press+.67*moving+u.rebound,0.,1.);
    float glass=.46+.21*u.hover+.33*lift;
    vec2 nxy=radial*(.09*d+.9*rim);
    vec3 n=vec3(nxy,sqrt(max(.01,1.-dot(nxy,nxy))));
    vec3 ray=refract(vec3(0.,0.,-1.),n,1./1.46);
    vec2 lens=v+ray.xy*(.06+.39*lift);
    // The meniscus rolls over the disc at the contact angle. Sample the
    // icon through both sides, so a single curved line inverts the ink.
    float lateral=dot(lens,crossAxis);
    float front=dot(lens,axis)+mix(-1.12,1.12,a)
          +moving*(.18-.52*lateral*lateral+.24*u.touch.x*lateral);
    float fill=smoothstep(-.045,.045,front);
    float film=bell(front/.11)*moving;
    vec4 face=mix(u.foreground*(.094+.03*u.hover),u.activeFill,fill);
    face=mix(face,vec4(.22,.22,.24,.50),press*.39);
    vec3 key=normalize(vec3(-.46+.72*u.touch.x,-.81+.43*u.touch.y,.67));
    float top=pow(max(0.,dot(n,key)),16.);
    float lower=pow(max(0.,dot(n,vec3(-key.xy,key.z))),21.);
    float glint=abs(dot(radial,normalize(key.xy)));
    float lip=smoothstep(.91,.972,d);
    float shadow=bell((d-.856)/.076);
    // A lighter inner contour keeps idle drops clear on pale panels.
    float shade=glass*(.28*shadow+.06*rim)*mix(1.,.42,u.activeInk.r*(1.-fill));
    face=mix(face,vec4(0.,0.,0.,1.),shade+.11*film);
    float shine=glass*(.55*top+.42*lower+lip*(.22+.62*glint)+.12*glint*bell((d-.74)/.065));
    face=mix(face,vec4(1.),min(.95,shine+.32*moving*bell((front-.048)/.057)));
    vec2 uv=.5+.5*(v+ray.xy*.27*lift-.05*press*v-.064*axis*film);
    float mark=texture(source,uv).a;
    vec4 ink=mix(u.foreground,u.activeInk,smoothstep(-.012,.012,front));
    fragColor=mix(face,ink,mark)*mask*u.qt_Opacity;
}
