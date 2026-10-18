#include <metal_stdlib>
using namespace metal;

struct MeshVertex {
    packed_float3 position;
    packed_float3 normal;
};

struct FrameUniforms {
    float4x4 viewProjectionMatrix;
    float4 cameraPosition;
    float4 keyLightDirection;
    float4 fillLightDirection;
    uint mode;
    // 标注圆环的直径（drawable 像素）。由 CPU 按 contentScale 换算好再传进来：
    // 写死像素的话，3x 屏上只剩 6pt，几乎点不中也看不清。
    float markerPointSize;
    float2 padding;
};

struct MaterialUniforms {
    float4 baseColorOpacity;
    float4 surface;
    float4 emissiveIridescence;
};

struct GroundUniforms {
    float4 center;
    // x/y 是椭圆半径，z 是不透明度。
    float4 extentOpacity;
};

struct GroundOut {
    float4 position [[position]];
    float2 normalizedPosition;
};

vertex GroundOut groundVertex(
    constant FrameUniforms &frame [[buffer(1)]],
    constant GroundUniforms &ground [[buffer(2)]],
    uint vertexID [[vertex_id]]
) {
    constexpr float2 corners[6] = {
        float2(-1.0, -1.0), float2(1.0, -1.0), float2(-1.0, 1.0),
        float2(-1.0, 1.0), float2(1.0, -1.0), float2(1.0, 1.0)
    };
    const float2 normalizedPosition = corners[vertexID];
    const float2 planePosition = normalizedPosition * ground.extentOpacity.xy;
    GroundOut out;
    out.position = frame.viewProjectionMatrix * float4(
        ground.center.x + planePosition.x,
        ground.center.y,
        ground.center.z + planePosition.y,
        1.0
    );
    out.normalizedPosition = normalizedPosition;
    return out;
}

fragment float4 groundShadowFragment(GroundOut in [[stage_in]], constant GroundUniforms &ground [[buffer(2)]]) {
    const float radiusSquared = dot(in.normalizedPosition, in.normalizedPosition);
    // 中心略浓、边缘迅速柔化，避免“贴了一张椭圆贴纸”的视觉感受。
    const float alpha = exp(-radiusSquared * 2.6) * (1.0 - smoothstep(0.42, 1.28, radiusSquared)) * ground.extentOpacity.z;
    return float4(0.0, 0.0, 0.0, alpha);
}

struct SurfaceOut {
    float4 position [[position]];
    float3 worldPosition;
    float3 normal;
};

vertex SurfaceOut insectVertex(
    const device MeshVertex *vertices [[buffer(0)]],
    constant FrameUniforms &frame [[buffer(1)]],
    uint vertexID [[vertex_id]]
) {
    const MeshVertex inputVertex = vertices[vertexID];
    SurfaceOut out;
    out.position = frame.viewProjectionMatrix * float4(float3(inputVertex.position), 1.0);
    out.worldPosition = float3(inputVertex.position);
    out.normal = normalize(float3(inputVertex.normal));
    return out;
}

fragment float4 insectFragment(
    SurfaceOut in [[stage_in]],
    constant FrameUniforms &frame [[buffer(0)]],
    constant MaterialUniforms &material [[buffer(1)]]
) {
    // 与网页的矢状切面相同：仅在“剖切”模式裁去 z 正向的一半。
    if (frame.mode == 1 && in.worldPosition.z > 0.0) {
        discard_fragment();
    }

    const float3 n = normalize(in.normal);
    const float3 v = normalize(frame.cameraPosition.xyz - in.worldPosition);
    const float3 key = normalize(frame.keyLightDirection.xyz);
    const float3 fill = normalize(frame.fillLightDirection.xyz);
    const float keyDiffuse = max(dot(n, key), 0.0);
    const float fillDiffuse = max(dot(n, fill), 0.0);
    const float roughness = clamp(material.surface.x, 0.05, 1.0);
    const float shininess = mix(96.0, 6.0, roughness);
    const float3 keyHalf = normalize(key + v);
    const float3 fillHalf = normalize(fill + v);
    const float specular = pow(max(dot(n, keyHalf), 0.0), shininess) * (0.18 + material.surface.z * 0.82)
        + pow(max(dot(n, fillHalf), 0.0), shininess * 0.7) * 0.12;
    const float fresnel = pow(1.0 - max(dot(n, v), 0.0), 5.0);
    const float iridescence = material.emissiveIridescence.w * fresnel;
    const float3 iridescentTint = mix(float3(0.30, 0.74, 0.94), float3(0.98, 0.46, 0.20), n.y * 0.5 + 0.5);
    // 轻微的感知提亮能保留深褐鞘翅的本色，也避免浅色观察台把它读成一整块黑。
    const float3 perceptualBase = mix(
        material.baseColorOpacity.rgb,
        sqrt(max(material.baseColorOpacity.rgb, float3(0.0))),
        0.24
    );
    const float3 diffuse = perceptualBase * (0.58 + keyDiffuse * 0.86 + fillDiffuse * 0.48);
    const float3 metalSpecular = mix(float3(0.95), material.baseColorOpacity.rgb, material.surface.y);
    // 为金属外壳补一道冷色轮廓光；薄翼则利用已有 transmission 参数接受背光。
    const float3 rim = mix(float3(0.38, 0.55, 0.64), perceptualBase, 0.45)
        * fresnel * (0.18 + material.surface.z * 0.22);
    const float transmission = material.surface.w * max(dot(-n, key), 0.0);
    const float3 transmittedLight = perceptualBase * transmission * 0.52;
    const float3 color = diffuse + metalSpecular * specular + rim + transmittedLight
        + iridescentTint * iridescence + material.emissiveIridescence.rgb;
    return float4(color, material.baseColorOpacity.a);
}

struct MarkerVertex {
    float3 position;
    float4 color;
};

struct MarkerOut {
    float4 position [[position]];
    float4 color;
    float pointSize [[point_size]];
};

vertex MarkerOut hotspotVertex(
    const device MarkerVertex *vertices [[buffer(0)]],
    constant FrameUniforms &frame [[buffer(1)]],
    uint vertexID [[vertex_id]]
) {
    MarkerOut out;
    out.position = frame.viewProjectionMatrix * float4(vertices[vertexID].position, 1.0);
    out.color = vertices[vertexID].color;
    out.pointSize = frame.markerPointSize;
    return out;
}

fragment float4 hotspotFragment(MarkerOut in [[stage_in]], float2 pointCoord [[point_coord]]) {
    const float distanceFromCenter = distance(pointCoord, float2(0.5));
    if (distanceFromCenter > 0.5 || distanceFromCenter < 0.23) discard_fragment();
    return in.color;
}
