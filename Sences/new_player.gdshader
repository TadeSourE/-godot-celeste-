shader_type canvas_item;

uniform vec2 center = vec2(0.5, 0.5); // 玩家在屏幕上的归一化坐标
uniform float radius = 0.0;           // 黑洞半径
uniform float aspect_ratio = 1.0;     // 屏幕宽高比

void fragment() {
    vec2 uv = SCREEN_UV;
    uv.x *= aspect_ratio;
    
    vec2 c = center;
    c.x *= aspect_ratio;
    
    // 如果像素距离中心的距离小于半径，则变成纯黑色，否则透明
    if (distance(uv, c) < radius) {
        COLOR = vec4(0.0, 0.0, 0.0, 1.0);
    } else {
        COLOR = vec4(0.0, 0.0, 0.0, 0.0);
    }
}