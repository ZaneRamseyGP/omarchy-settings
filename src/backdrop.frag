#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 crop;
    vec2 extent;
    float radius;
    float softness;
    float chroma;
    vec4 lens;
    float rounding;
} u;
layout(binding=1) uniform sampler2D paper;

void main() {
    vec2 p=qt_TexCoord0-.5;
    vec2 q=abs(p*u.extent)-.5*u.extent+u.radius;
    float d=u.radius-length(max(q,vec2(0.)))-min(max(q.x,q.y),0.);
    float a=u.qt_Opacity*smoothstep(-.5,.5,d);
    // Four bilinear taps smooth transitions between adjacent mip levels.
    vec2 uv=.5+p*u.crop;
    float bias=u.softness*8.;
    vec2 delta=.38*(exp2(bias)-1.)*u.crop/u.extent;
    vec3 color=(texture(paper,uv+delta,bias).rgb+
                texture(paper,uv-delta,bias).rgb+
                texture(paper,uv+vec2(delta.x,-delta.y),bias).rgb+
                texture(paper,uv+vec2(-delta.x,delta.y),bias).rgb)*.25;
    float y=dot(color,vec3(.2126,.7152,.0722));
    color=clamp(mix(vec3(y),color,u.chroma),0.,1.);
    if (u.lens.z>0.) {
        // Leave the wallpaper outside the movable sample in focus.
        float r=min(u.rounding,.5*min(u.lens.z,u.lens.w));
        vec2 h=abs(qt_TexCoord0*u.extent-u.lens.xy-.5*u.lens.zw)-.5*u.lens.zw+r;
        float depth=r-length(max(h,vec2(0.)))-min(max(h.x,h.y),0.);
        color=mix(texture(paper,uv).rgb,color,smoothstep(-.5,.5,depth));
    }
    fragColor=vec4(color*a,a);
}
