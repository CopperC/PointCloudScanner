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

// MARK: - Zero-Copy Live AR Camera Background Quad

struct CameraQuadOut {
    float4 position [[position]];
    float2 texCoord;
};

vertex CameraQuadOut cameraBackgroundVertexShader(
    uint vertexID [[vertex_id]],
    constant float3x3 &uvTransform [[buffer(0)]]
) {
    // Fullscreen triangle-strip quad in NDC (-1..1) with top-left UV origin
    const float2 positions[4] = {
        float2(-1.0, -1.0),
        float2( 1.0, -1.0),
        float2(-1.0,  1.0),
        float2( 1.0,  1.0)
    };
    const float2 baseUVs[4] = {
        float2(0.0, 1.0),
        float2(1.0, 1.0),
        float2(0.0, 0.0),
        float2(1.0, 0.0)
    };
    CameraQuadOut out;
    out.position = float4(positions[vertexID], 0.0, 1.0);
    float3 mapped = uvTransform * float3(baseUVs[vertexID], 1.0);
    out.texCoord = mapped.xy;
    return out;
}

fragment float4 cameraBackgroundFragmentShader(
    CameraQuadOut in [[stage_in]],
    texture2d<float> cameraTex [[texture(0)]],
    sampler texSampler [[sampler(0)]]
) {
    return float4(cameraTex.sample(texSampler, in.texCoord).rgb, 1.0);
}

// MARK: - Zero-Copy YCbCr -> RGBA Compute Conversion (BT.709 Video Range)

kernel void convertYCbCrToRGBA(
    texture2d<float, access::read> yTex [[texture(0)]],
    texture2d<float, access::read> cbcrTex [[texture(1)]],
    texture2d<half, access::write> outRGBA [[texture(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    uint outW = outRGBA.get_width();
    uint outH = outRGBA.get_height();
    if (gid.x >= outW || gid.y >= outH) return;

    float2 uv = (float2(gid) + 0.5) / float2(outW, outH);
    uint2 yCoord = min(uint2(uv * float2(yTex.get_width(), yTex.get_height())),
                       uint2(yTex.get_width() - 1, yTex.get_height() - 1));
    uint2 cCoord = min(uint2(uv * float2(cbcrTex.get_width(), cbcrTex.get_height())),
                       uint2(cbcrTex.get_width() - 1, cbcrTex.get_height() - 1));

    float y = yTex.read(yCoord).r;
    float2 cbcr = cbcrTex.read(cCoord).rg - float2(0.5, 0.5);
    float r = clamp(y + 1.402 * cbcr.y, 0.0, 1.0);
    float g = clamp(y - 0.344136 * cbcr.x - 0.714136 * cbcr.y, 0.0, 1.0);
    float b = clamp(y + 1.772 * cbcr.x, 0.0, 1.0);
    outRGBA.write(half4(half(r), half(g), half(b), 1.0h), gid);
}

// MARK: - GPU LiDAR Depth Unprojection & Physics-Grade Hygiene Compaction

struct MetalWorldSample {
    packed_float3 position;
    float depth;
    packed_float3 normal;
    float cosIncidence;
    uchar4 colorAndConfidence;
    uint hasNormal;
    uint pad0;
    uint pad1;
    uint pad2;
};

struct MetalUnprojectUniforms {
    float4x4 localToWorld;
    float3x3 localToWorldRot;
    uint2 depthSize;
    uint2 ySize;
    float fx;
    float fy;
    float cx;
    float cy;
    float scaleX;
    float scaleY;
    float minDepth;
    float maxDepth;
    float minCosIncidence;
    float rimBorderFraction;
    float flyingMaxGradient;
    float flyingRelativeRatio;
    float rawSmoothMaxDelta;
    float rawSmoothRelativeRatio;
    uint stride;
    uint minConfidence;
    uint enableRimMask;
    uint enableRawSmoothGate;
    uint enableFlyingPixelFilter;
    uint enableGrazingGate;
    uint enableHuberNormals;
    uint hasConfidenceMap;
    uint hasRawDepthMap;
    uint hasRawConfidenceMap;
    uint maxOutSamples;
};

struct MetalUnprojectStats {
    atomic_uint outCount;
    atomic_uint flyingRejected;
    atomic_uint grazingRejected;
    atomic_uint temporalRejected;
    atomic_uint rimMasked;
};

kernel void unprojectLiDARDepth(
    texture2d<float, access::read> depthTex [[texture(0)]],
    texture2d<uint, access::read> confTex [[texture(1)]],
    texture2d<float, access::read> rawDepthTex [[texture(2)]],
    texture2d<uint, access::read> rawConfTex [[texture(3)]],
    texture2d<float, access::read> yTex [[texture(4)]],
    texture2d<float, access::read> cbcrTex [[texture(5)]],
    constant MetalUnprojectUniforms &u [[buffer(0)]],
    device MetalWorldSample *outSamples [[buffer(1)]],
    device MetalUnprojectStats *stats [[buffer(2)]],
    uint2 gid [[thread_position_in_grid]]
) {
    uint col = gid.x * u.stride;
    uint row = gid.y * u.stride;
    if (col >= u.depthSize.x || row >= u.depthSize.y) return;

    float d = depthTex.read(uint2(col, row)).r;
    if (!isfinite(d) || d < u.minDepth || d > u.maxDepth) return;

    if (u.enableRimMask != 0) {
        float clamped = clamp(u.rimBorderFraction, 0.0, 0.20);
        uint marginX = uint(float(u.depthSize.x) * clamped);
        uint marginY = uint(float(u.depthSize.y) * clamped);
        if (col < marginX || col >= (u.depthSize.x - marginX) ||
            row < marginY || row >= (u.depthSize.y - marginY)) {
            atomic_fetch_add_explicit(&stats->rimMasked, 1u, memory_order_relaxed);
            return;
        }
    }

    uint conf = u.hasConfidenceMap != 0 ? confTex.read(uint2(col, row)).r : 2u;
    if (conf < u.minConfidence) return;

    if (u.enableRawSmoothGate != 0 && u.hasRawDepthMap != 0) {
        float rawD = rawDepthTex.read(uint2(col, row)).r;
        uint rawC = u.hasRawConfidenceMap != 0 ? rawConfTex.read(uint2(col, row)).r : conf;
        float maxDelta = max(u.rawSmoothMaxDelta, d * u.rawSmoothRelativeRatio);
        if (!isfinite(rawD) || rawD <= 0.0 || rawC == 0u || fabs(rawD - d) > maxDelta) {
            atomic_fetch_add_explicit(&stats->temporalRejected, 1u, memory_order_relaxed);
            return;
        }
    }

    float leftD = (col >= u.stride) ? depthTex.read(uint2(col - u.stride, row)).r : NAN;
    float rightD = (col + u.stride < u.depthSize.x) ? depthTex.read(uint2(col + u.stride, row)).r : NAN;
    float upD = (row >= u.stride) ? depthTex.read(uint2(col, row - u.stride)).r : NAN;
    float downD = (row + u.stride < u.depthSize.y) ? depthTex.read(uint2(col, row + u.stride)).r : NAN;

    if (u.enableFlyingPixelFilter != 0) {
        float threshold = max(u.flyingMaxGradient, d * u.flyingRelativeRatio);
        bool flying =
            (isfinite(leftD) && leftD > 0.0 && fabs(d - leftD) > threshold) ||
            (isfinite(rightD) && rightD > 0.0 && fabs(d - rightD) > threshold) ||
            (isfinite(upD) && upD > 0.0 && fabs(d - upD) > threshold) ||
            (isfinite(downD) && downD > 0.0 && fabs(d - downD) > threshold);
        if (flying) {
            atomic_fetch_add_explicit(&stats->flyingRejected, 1u, memory_order_relaxed);
            return;
        }
    }

    float3 camPos = float3((float(col) - u.cx) * d / u.fx, (float(row) - u.cy) * d / u.fy, d);
    float3 worldNormal = float3(0.0);
    float cosInc = 1.0;
    uint hasNormal = 0u;

    if (u.enableGrazingGate != 0 || u.enableHuberNormals != 0) {
        bool hasL = isfinite(leftD) && leftD > 0.0;
        bool hasR = isfinite(rightD) && rightD > 0.0;
        bool hasU = isfinite(upD) && upD > 0.0;
        bool hasD = isfinite(downD) && downD > 0.0;
        float3 pL = float3((float(col - u.stride) - u.cx) * leftD / u.fx, (float(row) - u.cy) * leftD / u.fy, leftD);
        float3 pR = float3((float(col + u.stride) - u.cx) * rightD / u.fx, (float(row) - u.cy) * rightD / u.fy, rightD);
        float3 pU = float3((float(col) - u.cx) * upD / u.fx, (float(row - u.stride) - u.cy) * upD / u.fy, upD);
        float3 pD = float3((float(col) - u.cx) * downD / u.fx, (float(row + u.stride) - u.cy) * downD / u.fy, downD);

        bool validDU = hasL || hasR;
        bool validDV = hasU || hasD;
        if (validDU && validDV) {
            float3 du = (hasL && hasR) ? (pR - pL) : (hasR ? (pR - camPos) : (camPos - pL));
            float3 dv = (hasU && hasD) ? (pD - pU) : (hasD ? (pD - camPos) : (camPos - pU));
            float3 rawN = cross(du, dv);
            float nLen = length(rawN);
            float rayLen = length(camPos);
            if (nLen > 1e-6 && rayLen > 1e-4) {
                float3 n = rawN / nLen;
                float3 toCam = -camPos / rayLen;
                float c = dot(n, toCam);
                if (c < 0.0) {
                    n = -n;
                    c = -c;
                }
                cosInc = min(1.0, c);
                if (u.enableGrazingGate != 0 && cosInc < u.minCosIncidence) {
                    atomic_fetch_add_explicit(&stats->grazingRejected, 1u, memory_order_relaxed);
                    return;
                }
                worldNormal = u.localToWorldRot * n;
                hasNormal = 1u;
            }
        }
    }

    uint outIdx = atomic_fetch_add_explicit(&stats->outCount, 1u, memory_order_relaxed);
    if (outIdx >= u.maxOutSamples) return;

    uint colorX = min(u.ySize.x - 1, uint(float(col) / u.scaleX));
    uint colorY = min(u.ySize.y - 1, uint(float(row) / u.scaleY));
    uint uvX = min(cbcrTex.get_width() - 1, colorX / 2);
    uint uvY = min(cbcrTex.get_height() - 1, colorY / 2);

    float luma = yTex.read(uint2(colorX, colorY)).r * 255.0;
    float2 cbcr = cbcrTex.read(uint2(uvX, uvY)).rg * 255.0 - float2(128.0, 128.0);
    uchar r = uchar(clamp(int(rint(luma + 1.402 * cbcr.y)), 0, 255));
    uchar g = uchar(clamp(int(rint(luma - 0.344136 * cbcr.x - 0.714136 * cbcr.y)), 0, 255));
    uchar b = uchar(clamp(int(rint(luma + 1.772 * cbcr.x)), 0, 255));

    float3 wp = (u.localToWorld * float4(camPos, 1.0)).xyz;
    MetalWorldSample sample;
    sample.position = packed_float3(wp);
    sample.depth = d;
    sample.normal = packed_float3(worldNormal);
    sample.cosIncidence = cosInc;
    sample.colorAndConfidence = uchar4(r, g, b, uchar(min(conf, 255u)));
    sample.hasNormal = hasNormal;
    sample.pad0 = 0u;
    sample.pad1 = 0u;
    sample.pad2 = 0u;
    outSamples[outIdx] = sample;
}
