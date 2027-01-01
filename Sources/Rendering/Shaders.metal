#include <metal_stdlib>
using namespace metal;

struct PointVertex {
    packed_float3 position;
    uchar4 colorAndConfidence;
};

struct LineVertex {
    packed_float3 position;
    uchar4 color;
};

struct PointUniforms {
    float4x4 viewProjectionMatrix;
    float pointSize;
    float minElevation;
    float maxElevation;
    uint colorMode;          // 0 = RGB, 1 = Elevation, 2 = Confidence, 3 = Semantic Class, 4 = Deviation
    uint minConfidence;      // 0..2
    uint cropEnabled;        // 0 or 1
    uint hasFlagsBuffer;     // 0 or 1
    uint hasDeviationBuffer; // 0 or 1
    float4 cropMin;
    float4 cropMax;
};

struct PointOut {
    float4 position [[position]];
    float pointSize [[point_size]];
    float4 color;
};

static float3 heatmapColor(float t) {
    float x = clamp(t, 0.0, 1.0);
    float3 c0 = float3(0.16, 0.24, 0.72);
    float3 c1 = float3(0.08, 0.72, 0.78);
    float3 c2 = float3(0.95, 0.82, 0.18);
    float3 c3 = float3(0.92, 0.24, 0.18);
    if (x < 0.33) {
        return mix(c0, c1, x / 0.33);
    } else if (x < 0.66) {
        return mix(c1, c2, (x - 0.33) / 0.33);
    } else {
        return mix(c2, c3, (x - 0.66) / 0.34);
    }
}

static float3 semanticClassColor(uint classID) {
    switch (classID) {
        case 1: return float3(176.0, 128.0, 86.0) / 255.0;   // Floor
        case 2: return float3(72.0, 164.0, 245.0) / 255.0;   // Wall
        case 3: return float3(168.0, 124.0, 246.0) / 255.0;  // Ceiling
        case 4: return float3(246.0, 154.0, 62.0) / 255.0;   // Door
        case 5: return float3(64.0, 224.0, 232.0) / 255.0;   // Window
        case 6: return float3(52.0, 206.0, 178.0) / 255.0;   // Surface
        case 7: return float3(74.0, 214.0, 112.0) / 255.0;   // Object
        case 8: return float3(244.0, 88.0, 178.0) / 255.0;   // Trim
        case 9: return float3(238.0, 92.0, 92.0) / 255.0;    // Pipe
        case 10: return float3(250.0, 212.0, 52.0) / 255.0;  // Conduit
        case 11: return float3(148.0, 216.0, 236.0) / 255.0; // Duct
        case 12: return float3(255.0, 68.0, 132.0) / 255.0;  // Penetration
        case 13: return float3(232.0, 118.0, 66.0) / 255.0;  // Column
        case 14: return float3(218.0, 148.0, 58.0) / 255.0;  // Beam
        case 15: return float3(136.0, 116.0, 98.0) / 255.0;  // Footing
        case 16: return float3(192.0, 162.0, 112.0) / 255.0; // Stair
        case 17: return float3(182.0, 174.0, 122.0) / 255.0; // Ramp
        case 18: return float3(204.0, 210.0, 224.0) / 255.0; // Railing
        case 19: return float3(176.0, 84.0, 72.0) / 255.0;   // Roof
        case 20: return float3(94.0, 208.0, 248.0) / 255.0;  // Curtain Wall
        case 21: return float3(92.0, 232.0, 172.0) / 255.0;  // Flow Terminal
        case 22: return float3(248.0, 182.0, 68.0) / 255.0;  // Distribution Control
        case 23: return float3(228.0, 72.0, 72.0) / 255.0;   // Pipe Fitting
        case 24: return float3(118.0, 198.0, 228.0) / 255.0; // Duct Fitting
        case 25: return float3(138.0, 172.0, 255.0) / 255.0; // Space
        default: return float3(142.0, 148.0, 160.0) / 255.0; // Unclassified
    }
}

static float3 deviationColor(uchar byteVal) {
    if (byteVal == 0) {
        return float3(0.28, 0.30, 0.36); // Unmatched
    }
    float t = float(byteVal - 1) / 254.0; // 0..1 across 0..150 mm
    if (t <= 0.10) {
        return float3(0.16, 0.84, 0.44); // LOA 30+ (<=15 mm) Green
    } else if (t <= 0.33) {
        float u = (t - 0.10) / 0.23;
        return mix(float3(0.16, 0.84, 0.44), float3(0.98, 0.82, 0.18), u); // 15..50 mm Yellow
    } else if (t <= 0.67) {
        float u = (t - 0.33) / 0.34;
        return mix(float3(0.98, 0.82, 0.18), float3(0.98, 0.48, 0.14), u); // 50..100 mm Amber
    } else {
        float u = (t - 0.67) / 0.33;
        return mix(float3(0.98, 0.48, 0.14), float3(0.92, 0.20, 0.18), u); // >100 mm Red
    }
}

vertex PointOut pointVertexShader(
    uint vertexID [[vertex_id]],
    const device PointVertex *vertices [[buffer(0)]],
    constant PointUniforms &uniforms [[buffer(1)]],
    const device uchar *pointFlags [[buffer(2)]],
    const device uchar *deviationBytes [[buffer(3)]]
) {
    PointVertex v = vertices[vertexID];
    float3 worldPos = float3(v.position);
    uint confidence = uint(v.colorAndConfidence.w);

    PointOut out;
    if (confidence < uniforms.minConfidence) {
        out.position = float4(2.0, 2.0, 2.0, 1.0);
        out.pointSize = 0.0;
        out.color = float4(0.0);
        return out;
    }

    float4 clip = uniforms.viewProjectionMatrix * float4(worldPos, 1.0);
    out.position = clip;

    uchar flags = uniforms.hasFlagsBuffer != 0 ? pointFlags[vertexID] : 0;
    uint classID = uint(flags & 0x3F);
    bool isCoreSelected = (flags & 0x40) != 0;
    bool isFringeSelected = (flags & 0x80) != 0;

    float dist = max(clip.w, 0.25);
    float boost = (isCoreSelected || isFringeSelected) ? 1.35 : 1.0;
    out.pointSize = clamp(uniforms.pointSize * boost * (2.6 / dist), 1.75, 18.0);

    float3 rgb;
    if (uniforms.colorMode == 0) {
        rgb = float3(v.colorAndConfidence.xyz) / 255.0;
    } else if (uniforms.colorMode == 1) {
        float denom = max(uniforms.maxElevation - uniforms.minElevation, 0.001);
        float t = (worldPos.y - uniforms.minElevation) / denom;
        rgb = heatmapColor(t);
    } else if (uniforms.colorMode == 2) {
        if (confidence == 0) {
            rgb = float3(0.95, 0.26, 0.24);
        } else if (confidence == 1) {
            rgb = float3(0.98, 0.78, 0.18);
        } else {
            rgb = float3(0.18, 0.84, 0.44);
        }
    } else if (uniforms.colorMode == 4) {
        uchar devByte = uniforms.hasDeviationBuffer != 0 ? deviationBytes[vertexID] : 0;
        rgb = deviationColor(devByte);
    } else {
        rgb = semanticClassColor(classID);
    }

    if (isCoreSelected) {
        rgb = mix(rgb, float3(0.15, 0.92, 1.0), 0.72);
    } else if (isFringeSelected) {
        rgb = mix(rgb, float3(1.0, 0.26, 0.78), 0.75);
    }

    float alpha = 1.0;
    if (uniforms.cropEnabled != 0) {
        bool inside =
            worldPos.x >= uniforms.cropMin.x && worldPos.x <= uniforms.cropMax.x &&
            worldPos.y >= uniforms.cropMin.y && worldPos.y <= uniforms.cropMax.y &&
            worldPos.z >= uniforms.cropMin.z && worldPos.z <= uniforms.cropMax.z;
        if (!inside) {
            rgb *= 0.22;
            alpha = 0.25;
        }
    }

    out.color = float4(rgb, alpha);
    return out;
}

fragment float4 pointFragmentShader(
    PointOut in [[stage_in]],
    float2 pointCoord [[point_coord]]
) {
    float2 centered = pointCoord - float2(0.5);
    float distSq = dot(centered, centered);
    if (distSq > 0.25) {
        discard_fragment();
    }
    return in.color;
}

struct LineOut {
    float4 position [[position]];
    float4 color;
};

vertex LineOut lineVertexShader(
    uint vertexID [[vertex_id]],
    const device LineVertex *vertices [[buffer(0)]],
    constant PointUniforms &uniforms [[buffer(1)]]
) {
    LineVertex v = vertices[vertexID];
    LineOut out;
    out.position = uniforms.viewProjectionMatrix * float4(float3(v.position), 1.0);
    out.color = float4(v.color) / 255.0;
    return out;
}

fragment float4 lineFragmentShader(LineOut in [[stage_in]]) {
    return in.color;
}

struct MeshVertexIn {
    packed_float3 position;
    packed_float3 normal;
    uchar4 color;
    packed_float2 uv;
};

struct MeshUniforms {
    float4x4 viewProjectionMatrix;
    float minElevation;
    float maxElevation;
    uint useTexture;
    uint isWireframe;
};

struct MeshOut {
    float4 position [[position]];
    float3 normal;
    float4 color;
    float2 uv;
};

vertex MeshOut meshVertexShader(
    uint vertexID [[vertex_id]],
    const device MeshVertexIn *vertices [[buffer(0)]],
    constant MeshUniforms &uniforms [[buffer(1)]]
) {
    MeshVertexIn v = vertices[vertexID];
    MeshOut out;
    out.position = uniforms.viewProjectionMatrix * float4(float3(v.position), 1.0);
    out.normal = float3(v.normal);
    out.color = float4(v.color) / 255.0;
    out.uv = float2(v.uv);
    return out;
}

fragment float4 meshFragmentShader(
    MeshOut in [[stage_in]],
    constant MeshUniforms &uniforms [[buffer(1)]],
    texture2d<float> colorTex [[texture(0)]],
    sampler texSampler [[sampler(0)]]
) {
    if (uniforms.isWireframe != 0) {
        return float4(0.28, 0.88, 0.96, 0.65);
    }
    float3 baseColor = uniforms.useTexture != 0
        ? colorTex.sample(texSampler, in.uv).rgb
        : in.color.rgb;
    float3 n = normalize(in.normal);
    float3 keyDir = normalize(float3(0.45, 0.82, 0.35));
    float3 fillDir = normalize(float3(-0.55, 0.25, -0.70));
    float keyLight = abs(dot(n, keyDir));
    float fillLight = abs(dot(n, fillDir)) * 0.45;
    float ambient = uniforms.useTexture != 0 ? 0.68 : 0.44;
    float shade = clamp(ambient + keyLight * 0.46 + fillLight * 0.24, 0.35, 1.15);
    return float4(baseColor * shade, 1.0);
}
