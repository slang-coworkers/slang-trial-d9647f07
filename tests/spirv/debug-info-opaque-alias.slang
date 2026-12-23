//TEST:SIMPLE(filecheck=CHECK):-target spirv -entry debugResourceAliases -stage compute -g2 -O0 -emit-spirv-directly

// Function-local aliases of opaque resource values must receive source-level
// debug records: a DebugLocalVariable plus a DebugValue bound to the opaque
// SSA value. No backing function-scope OpVariable / DebugDeclare is expected
// for opaque handles, so one must not be emitted for them.

[[vk::binding(0)]]
Texture2D<float4> inputTexture;

[[vk::binding(1)]]
SamplerState inputSampler;

[[vk::binding(2)]]
RWStructuredBuffer<float4> results;

[shader("compute")]
[numthreads(1, 1, 1)]
void debugResourceAliases(uint3 threadId : SV_DispatchThreadID)
{
    // Scalar control: still gets the full DebugLocalVariable/DebugDeclare/DebugValue set.
    int scalarMarker = 5;
    Texture2D<float4> textureAlias = inputTexture;
    SamplerState samplerAlias = inputSampler;

    float2 uv = (float2(threadId.xy) + 0.5) / 64.0;
    float4 sampledValue = textureAlias.SampleLevel(samplerAlias, uv, 0.0);
    results[threadId.x] =
        sampledValue + float4(float(scalarMarker) * 0.001, 0.0, 0.0, 0.0);
}

// The aliases get their own debug names.
// CHECK-DAG: %[[TEXTURE_ALIAS_NAME:[0-9]+]] = OpString "textureAlias"
// CHECK-DAG: %[[SAMPLER_ALIAS_NAME:[0-9]+]] = OpString "samplerAlias"

// Each alias is a source-level local with its own SSA value: DebugLocalVariable,
// then a DebugValue associating the loaded opaque handle, with no DebugDeclare
// (opaque handles have no backing function-scope OpVariable).
// CHECK-DAG: %[[TEXTURE_ALIAS_VAR:[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable %[[TEXTURE_ALIAS_NAME]]
// CHECK-DAG: %[[SAMPLER_ALIAS_VAR:[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable %[[SAMPLER_ALIAS_NAME]]

// The scalar control keeps the full record set.
// CHECK-DAG: %[[SCALAR_NAME:[0-9]+]] = OpString "scalarMarker"
// CHECK-DAG: %[[SCALAR_VAR:[A-Za-z_0-9]+]] = OpExtInst %void %{{[0-9]+}} DebugLocalVariable %[[SCALAR_NAME]]
// CHECK: DebugDeclare %[[SCALAR_VAR]]
// CHECK: DebugValue %[[TEXTURE_ALIAS_VAR]]
// CHECK: DebugValue %[[SAMPLER_ALIAS_VAR]]

// No backing OpVariable is emitted for the opaque aliases.
// CHECK-NOT: DebugDeclare %[[TEXTURE_ALIAS_VAR]]
// CHECK-NOT: DebugDeclare %[[SAMPLER_ALIAS_VAR]]
