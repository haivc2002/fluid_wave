#version 460 core
#include <flutter/runtime_effect.glsl>

uniform vec2 uResolution;
uniform sampler2D uTexture;
uniform float uStrength;
uniform float uRadius;
uniform vec2 uCenter;
uniform float uBand;
uniform float uOutgoing;

out vec4 fragColor;

vec4 sampleInput(vec2 uv) {
    uv = clamp(uv, 0.5 / uResolution, 1.0 - 0.5 / uResolution);
#ifdef IMPELLER_TARGET_OPENGLES
#ifndef IMPELLER_OPENGLES_UNFLIPPED_DEPRECATED
    uv.y = 1.0 - uv.y;
#endif
#endif
    return texture(uTexture, uv);
}

void main() {
    vec2 uv = FlutterFragCoord().xy / uResolution;
    vec2 center = uCenter;
    vec2 dir = uv - center;

    float aspect = uResolution.x / uResolution.y;
    vec2 circularDir = vec2(dir.x * aspect, dir.y);
    float dist = length(circularDir);

    vec4 finalColor = vec4(0.0);

    float delta = dist - uRadius;
    float coverage = 1.0;
    float effectFactor;
    if (uBand > 0.0) {
        // Both layers use the same signed distance and sampling coordinates.
        float feather = uBand * 0.45;
        if (uOutgoing > 0.5) {
            coverage = smoothstep(-feather, feather, delta);
            if (coverage == 0.0) {
                fragColor = vec4(0.0);
                return;
            }
        }
        effectFactor = 1.0 - smoothstep(0.0, uBand, abs(delta));
    } else {
        effectFactor = dist < uRadius
            ? 1.0 - cos(dist / uRadius * 1.57079632679) : 0.0;
    }
    if (effectFactor > 0.0 && uStrength != 0.0) {
        const int SAMPLES = 12;
        const float GOLDEN_ANGLE = 2.3999632;
        float blurAmount = abs(uStrength) * effectFactor * 0.03;
        float dispersionBase = uStrength * effectFactor;
        // Bound displacement by the ring width to avoid pulling distant pixels in.
        if (uBand > 0.0) {
            dispersionBase *= min(1.0, uBand / max(dist, 0.0001));
        }
        float magR = 1.0 - dispersionBase * 1.08;
        float magG = 1.0 - dispersionBase * 1.00;
        float magB = 1.0 - dispersionBase * 0.92;

        for (int i = 0; i < SAMPLES; i++) {
            float r = sqrt(float(i) / float(SAMPLES));
            float theta = float(i) * GOLDEN_ANGLE;
            vec2 offset = vec2(cos(theta), sin(theta)) * r * blurAmount;
            vec2 correctedOffset = vec2(offset.x / aspect, offset.y);
            finalColor.r += sampleInput(center + (dir + correctedOffset) * magR).r;
            vec4 green = sampleInput(center + (dir + correctedOffset) * magG);
            finalColor.g += green.g;
            finalColor.a += green.a;
            finalColor.b += sampleInput(center + (dir + correctedOffset) * magB).b;
        }
        finalColor /= float(SAMPLES);


    } else {
        finalColor = sampleInput(uv);
    }

    fragColor = finalColor * coverage;
}
