#version 460 core
#include <flutter/runtime_effect.glsl>

precision highp float;

// A past day's light behind the Day screen: it falls from the top and fades
// into the background. Still, so it's drawn once (see DayLightBackground).
uniform vec2 uSize;
uniform vec4 uLight;
uniform vec4 uBase;
// 1 when it rained: faint slanted streaks where the light is.
uniform float uRain;

out vec4 fragColor;

// Where the light has faded out, as a share of the height.
const float kReach = 0.72;
const float kStreakSpacing = 13.0;

float hash(vec2 p) {
  p = fract(p * vec2(0.1031, 0.1030));
  p += dot(p, p.yx + 33.33);
  return fract((p.x + p.y) * p.x);
}

void main() {
  vec2 pos = FlutterFragCoord().xy;
  vec2 uv = pos / uSize;

  // Reaches a little lower right of the middle, like light from a window.
  float side = uv.x - 0.7;
  float depth = clamp(uv.y * (1.0 + 0.35 * side * side) / kReach, 0.0, 1.0);
  float strength = (1.0 - depth) * (1.0 - depth);
  vec3 color = mix(uBase.rgb, uLight.rgb, strength);

  if (uRain > 0.0) {
    float across = (pos.x + pos.y * 0.18) / kStreakSpacing;
    float lane = floor(across);
    float line = 1.0 - smoothstep(0.03, 0.09, abs(fract(across) - 0.5));
    // Each lane is broken into drops of its own length and place.
    float along = pos.y / (60.0 + 70.0 * hash(vec2(lane, 1.0)));
    float drop = fract(along + hash(vec2(lane, 2.0)));
    float streak = line * smoothstep(0.35, 0.8, drop) * step(drop, 0.96);
    color += vec3(0.10 * uRain * streak * strength);
  }

  // Less than one color step of noise: no bands in the slow fade.
  color += vec3((hash(pos) - 0.5) / 255.0);
  fragColor = vec4(clamp(color, 0.0, 1.0), 1.0);
}
