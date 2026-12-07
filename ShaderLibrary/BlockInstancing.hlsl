#ifndef PIXELENGINE_BLOCK_INSTANCING_INCLUDED
#define PIXELENGINE_BLOCK_INSTANCING_INCLUDED

// Per-instance block data for the indirect block draw.
//
// The buffer is two float4 elements per instance and the layout does not grow: element 2i is the
// center of the block's own box (xyz) and a packed word (w), element 2i + 1 is the instance color
// (rgba). The C# side writes the pairs and binds the buffer globally; the draw call's instance
// index selects the pair.
//
// The word in w sits in the low mantissa: a float32 holds an integer below 2^24 exactly, so the
// bit fields below are the word's own layout and not the float's.
//
//   bits 0..5   the six-face occupancy mask. The block draw writes zeros there today, and the
//               plasma writes its own mask into its own instance buffer. Both buffers keep the mask
//               in the same bits, so one reader names one layout and a later reader does not spend
//               a bit twice.
//   bits 6..9   the size class: the block's span as a signed halving exponent of one whole cell.
//               Zero is a whole cell, one is half, two is a quarter, and a negative value — two's
//               complement in the field — is wider than a cell: minus one is two cells. A row that
//               carries no size class decodes as zero and draws at the cell's full scale.
//   bits 10..31 spare, 22 bits.
//
// The class is the block's own size, and it is one mapping on both sides: the C# side that writes
// the word and this decode name the same signed halvings. The mesh is a unit cube, so the vertex
// stage multiplies it by the class's scale, which is the cell's size over two to the class — a
// constant halving below a cell and a doubling above one. That is the lattice this shader ships:
// 4 subcells per cell, 1 world unit per cell, and 1 world unit per level. A config that moves
// those numbers needs the same change here, and the C# side reads its own config so a drift fails
// a test beside this constant.
//
// The keyword is a shader_feature_local, so only the material that requests it compiles the
// instanced variants. No other material using this shader pays for the path.

#if defined(_BLOCK_INSTANCED)

// The args buffer is read by the GPU and never by the shader.
//
// The instance count lives in the args buffer the submission carries, and the draw runs that count.
// The shader's only job is to index the instance pairs with the draw's own SV_InstanceID.
//
// UnityIndirect.cginc is not part of that contract on this pipeline. That file sits in
// Editor/Data/Resources/CGIncludes, beside UnityInstancing.cginc, which is the built-in pipeline's CG
// include set. No file in com.unity.render-pipelines.core or
// com.unity.render-pipelines.universal names it, its InitIndirectDrawArgs helper, or its
// GetIndirectInstanceID helper, and URP never binds the unity_IndirectDrawArgs buffer those helpers
// read. An unbound buffer read returns zeros, so the helper returns the index unchanged and the shader
// is correct by accident and not by contract. The built-in pipeline is obsolete from Unity 7.0, so a
// dependency on that file is a dependency that ends.
//
// This is the shape the A3c1 screen check recorded as "one slab": the counters said drawn=9 and the
// screen showed one cube. The counters were the half that was true, and the cause was Unity's
// instancing machinery, recorded below and in Docs/phase3-block-rendering.md.

StructuredBuffer<float4> _BlockInstances;

// The instance index the draw call numbers, and the attribute that carries it.
//
// The index comes from the draw, and the two paths name it through different fields.
//
// Under Unity's instancing macros, INSTANCING_ON and DOTS_INSTANCING_ON alike, the field is
// `instanceID`, declared by UNITY_VERTEX_INPUT_INSTANCE_ID and set by UNITY_SETUP_INSTANCE_ID. Unity
// owns the per-instance property data on those paths, and a draw runs as many instances as that data
// holds. A RenderParams submission from a MonoBehaviour has one renderer, so that data is one instance
// deep and the args buffer's count is ignored. That is the shape the A3c1 "one slab" record saw: the
// counters said drawn=9 and the screen showed one cube.
//
// In the plain variant that field does not exist, so the pass structs declare SV_InstanceID themselves.
// That is the variant this draw takes today, because the material is SRP-batcher compatible and URP
// submits it through the SRP Batcher, where the args buffer's count is the instance count.
//
// The rule that keeps the draw honest is the property block and not the material's instancing flag. A
// member of UnityPerMaterial that names no declared property makes the material SRP-batcher
// incompatible, and an incompatible material with GPU instancing enabled lands on the legacy
// GPU-instancing path, where a RenderParams submission runs one instance at the renderer's culling
// transform, the draw bounds' center. Measured: with the property block fixed, the block material drew
// all 48 instances with m_EnableInstancingVariants set to 1 and with it set to 0. The flag is inert on
// an SRP-batched material.
#if UNITY_ANY_INSTANCING_ENABLED
    #define BLOCK_INSTANCE_ID(input) (input).instanceID
    #define BLOCK_INSTANCE_ID_ATTRIBUTE()
#else
    #define BLOCK_INSTANCE_ID(input) (input).blockInstanceID
    #define BLOCK_INSTANCE_ID_ATTRIBUTE() uint blockInstanceID : SV_InstanceID;
#endif

float4 GetBlockInstancePosition(uint instanceID)
{
    return _BlockInstances[instanceID * 2];
}

float4 GetBlockInstanceColor(uint instanceID)
{
    return _BlockInstances[instanceID * 2 + 1];
}

// The block's world position.
//
// The RenderMesh* submission family carries no object transform — `RenderParams` has no matrix field
// on Unity 6.6 — so unity_ObjectToWorld on this draw is Unity's own value for the submission, and the
// play-mode screen check measured it as the draw bounds' center. Every block the draw placed landed
// on its own cell plus that center, in x and in z, and nothing logged it.
//
// So the placement never touches the object-to-world matrices. The instance pair IS the world cell
// center, the mesh is a unit cube centered at the origin, and the view matrices do the rest.
// The size class the row carries: the block's span as a signed halving exponent of one whole
// cell. The field is four bits and two's complement, so classes zero to seven are halvings of a
// cell and classes eight to fifteen are doublings of one.
int GetBlockSizeClass(uint instanceID)
{
    // The word arrives as a float, so it rounds before it shifts. The stored value never exceeds
    // 2^24, so the round is exact and not a tolerance.
    float word = GetBlockInstancePosition(instanceID).w;
    uint field = ((uint)round(word) >> 6u) & 0xFu;
    return (int)field - ((field & 0x8u) != 0u ? 16 : 0);
}

// One side of the block's box in world units. The mesh is a unit cube, so the scale is the side:
// a whole cell draws at 1, a quarter cell at 0.25, and two cells at 2. See the lattice note in
// the layout comment above — the step is a signed halving of a cell.
float GetBlockWorldScale(uint instanceID)
{
    return exp2((float)(-GetBlockSizeClass(instanceID)));
}

float3 GetBlockPositionWS(float3 positionOS, uint instanceID)
{
    // The cube scales about its own center before the center moves, so the position rule and the
    // size in the same row describe one box: the anchor corner plus half the scaled side is where
    // the scaled cube's center sits. The C# side writes that center from the same span.
    return positionOS * GetBlockWorldScale(instanceID) + GetBlockInstancePosition(instanceID).xyz;
}

#endif

// The keyword is off: the attribute the pass structs declare is empty, and no instance index exists.
#ifndef BLOCK_INSTANCE_ID_ATTRIBUTE
    #define BLOCK_INSTANCE_ID_ATTRIBUTE()
#endif
#endif
