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
} u;
layout(binding=1) uniform sampler2D paper;

void main() {
    vec2 p=qt_TexCoord0-.5;
    vec2 q=abs(p*u.extent)-.5*u.extent+u.radius;
    float d=u.radius-length(max(q,vec2(0.)))-min(max(q.x,q.y),0.);
    float a=u.qt_Opacity*smoothstep(-.5,.5,d);
    vec2 uv=.5+p*u.crop;
    float bias=u.softness*3.6;
    vec2 delta=.33*(exp2(bias)-1.)*u.crop/u.extent;
    vec3 color=.25*(texture(paper,uv+delta,bias).rgb+texture(paper,uv-delta,bias).rgb
        +texture(paper,uv+vec2(delta.x,-delta.y),bias).rgb
        +texture(paper,uv+vec2(-delta.x,delta.y),bias).rgb);
    float y=dot(color,vec3(.2126,.7152,.0722));
    color=clamp(mix(vec3(y),color,u.chroma),0.,1.);
    fragColor=vec4(color*a,a);
}
