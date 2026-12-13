#version 440
layout(location=0) in vec2 qt_TexCoord0;
layout(location=0) out vec4 fragColor;
layout(std140,binding=0) uniform buf {
    mat4 qt_Matrix;
    float qt_Opacity;
    vec2 extent;
    vec2 crop;
    float radius;
} u;
layout(binding=1) uniform sampler2D source;

void main() {
    vec2 uv=qt_TexCoord0-.5;
    float r=min(u.radius,.5*min(u.extent.x,u.extent.y));
    vec2 q=abs(uv*u.extent)-.5*u.extent+r;
    float d=r-length(max(q,vec2(0.)));
    float mask=smoothstep(-.5,.5,d);
    fragColor=texture(source,.5+uv*u.crop)*(u.qt_Opacity*mask);
}
