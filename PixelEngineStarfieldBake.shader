Shader "PixelEngine/Starfield Bake"
{
    // One GPU bake of the star field the panorama atlas stores.
    //
    // The pass writes one bake target: the yaw strip (every yaw cell inside one wide image) or the
    // nadir cell. A pass declares its target size in _FieldDims, and every lattice in the field
    // wraps at that size. The strip pass therefore repeats at exactly the strip width, so the
    // strip's right edge sits beside its left edge, the ring seam stays continuous, and each yaw
    // cell is a slice of one continuous picture. A feature that crosses a cell boundary needs no
    // extra rule, because the bake carries no cell grid inside the strip.
    //
    // The pass carries no time term. A bake of one seed writes the same pixels on every run, so a
    // same-seed re-bake reads the same look, and a cache file holds the picture the bake produced.
    // Moving stars and twinkles live on the real-time star layer and never inside a baked picture.
    //
    // _StarStrength answers 0.0 for the nadir cell. Crisp star dots live only on the layer that
    // rolls with a nadir yaw press, so a baked nadir picture is soft haze.
    //
    // Output is opaque, alpha 1.0. The canvas composites the atlas with source-alpha blending, so a
    // baked alpha below 1.0 lets the layers behind the background show through the background.
    //
    // Band quantization is the PixelEngineLit step, floor(value * steps) / steps, applied to scalar
    // tones. The deep-space bands land on authored steps. The nebula color walks
    // a ramp of palette stops and blends between adjacent stops, so the band flows in the palette
    // family instead of sitting in three flat steps.
    //
    // The bake draws no output quantization: no dither, no nearest-swatch snap, and no
    // two-swatch blend. The shader's primary colors are the palette colors the recipe writes,
    // and the shader's own band machinery blends between them, so the picture flows with the
    // palette instead of matching it texel for texel.
    //
    // Every field lattice wraps at the bake target: the sky wash, the spine wave, the warp, the band
    // edge wander, the temperature split, the cavity carve, and the dust lane all read periodic
    // coordinates, so the strip's right edge sits beside its left edge at every seed. The spine is a
    // great-circle wave, y center as a sine of the strip fraction, because a tilted straight line
    // across the strip cannot wrap.
    //
    // BG13 refinements: the cavity anchors to the band's spine and carves its wall with a
    // two-octave domain warp; its rim stands only on the downstream side of the pocket's shock,
    // broken by a filament noise, and works on the band's own density — the core subtracts gas and
    // the rim adds a stepped boost — instead of drawing a ring over the nebula. The rim's visible
    // contribution lands in discrete levels, an off level plus a dim shoulder, a brighter crest, and
    // occasional hot knots, in both routes it draws on — the density boost and the rim tint — while
    // the wall's silhouette, the shock side, the filament breakup, and the nadir softening stay
    // smooth, so the rim reads as a stepped ionization front instead of a smooth glow. The nebula band walks
    // a four-octave filament field, its edges wander on their own noise, and a broad temperature
    // field re-ranges how far each region of sky walks the ramp. The dust silhouettes quantize to
    // flat plateaus, and the secondary veil composites behind the stars instead of over them. The
    // galaxies stratify into azimuth bands and stay out of the cavity pockets.

    Properties
    {
        [Header(Bake target)]
        _FieldDims("Bake target size (texels)", vector) = (964, 544, 0, 0)

        [Header(Seed)]
        _Seed("Field seed", int) = 1

        [Header(Deep space)]
        _DeepTop("Deep color (view top)", Color) = (0.102, 0.098, 0.196, 1)
        _DeepBottom("Deep color (view bottom)", Color) = (0.055, 0.027, 0.106, 1)
        _GradientBands("Gradient bands", Range(2, 32)) = 14
        _SkyWashWarp("Sky wash warp (field pixels)", Range(0, 200)) = 60
        _SkyWashScale("Sky wash scale (per field pixel)", float) = 0.0008

        [Header(Nebula band)]
        _NebulaAngle("Spine wave phase (degrees)", Range(0, 360)) = 100
        _NebulaWaveAmp("Spine wave amplitude (field pixels)", Range(0, 240)) = 60
        _NebulaWaveAmp2("Spine second harmonic (field pixels)", Range(0, 120)) = 18
        _NebulaOffset("Band offset (field pixels)", float) = 0
        _NebulaWidth("Band width (field pixels)", float) = 40
        _NebulaScale("Detail scale (per field pixel)", float) = 0.075
        _NebulaRidgeMix("Ridge mix (smooth to ridged)", Range(0, 1)) = 0.5
        _NebulaDustScale("Dust lane scale (x)", Range(0.2, 1.5)) = 0.6
        _NebulaWarp("Domain warp (field pixels)", float) = 8
        _NebulaEdgeWarp("Edge wander (field pixels)", Range(0, 120)) = 40
        _NebulaTempSplit("Temperature split", Range(0, 1)) = 0.5
        _NebulaFloor("Detail floor", Range(0, 0.9)) = 0.28
        _NebulaContrast("Detail contrast", Range(0.5, 6)) = 2.6
        _NebulaBands("Density bands", Range(2, 32)) = 6
        _NebulaCover("Coverage", Range(0, 1)) = 0.85
        _EdgeBlend("Edge blend into the sky", Range(0, 1)) = 0.4
        _NebulaRamp0("Ramp stop 0 (dense edge)", Color) = (0.231, 0.078, 0.263, 1)
        _NebulaRamp1("Ramp stop 1", Color) = (0.384, 0.141, 0.380, 1)
        _NebulaRamp2("Ramp stop 2", Color) = (0.576, 0.220, 0.561, 1)
        _NebulaRamp3("Ramp stop 3", Color) = (0.796, 0.322, 0.788, 1)
        _NebulaRamp4("Ramp stop 4", Color) = (0.953, 0.537, 0.961, 1)
        _NebulaRamp5("Ramp stop 5", Color) = (0.992, 0.824, 0.929, 1)
        _NebulaRamp6("Ramp stop 6", Color) = (0.780, 0.812, 0.867, 1)
        _NebulaRamp7("Ramp stop 7 (bright core)", Color) = (0.580, 0.992, 1.000, 1)
        _DustTint("Dust silhouette tint", Color) = (0.224, 0.122, 0.129, 1)
        _LaneScale("Dust lane scale (per field pixel)", float) = 0.055
        _LaneDepth("Dust lane depth", Range(0, 1)) = 0.6
        _DustQuant("Dust quantize (0 = smooth)", Range(0, 8)) = 4
        _CavityCount("Ionization cavities", Range(0, 3)) = 2
        _CavityRadius("Cavity radius (x cell height)", Range(0.08, 0.4)) = 0.22
        _CavityWobble("Cavity wall wobble", Range(0, 1)) = 0.5
        _CavityCarve("Density carve", Range(0, 1)) = 0.6
        _CavityShock("Shock rim asymmetry", Range(0, 1)) = 0.55
        _CavityCore("Cavity core fill", Range(0, 1)) = 0.6
        _CavityRim("Cavity rim weight", Range(0, 1)) = 0.75
        _CavityRimColor("Cavity rim color", Color) = (0.878, 0.455, 0.22, 1)

        [Header(Stars)]
        _StarStrength("Star strength", Range(0, 1)) = 1
        _StarDensity("Star density", Range(0, 1)) = 0.8
        _StarSizeMix("Star size mix (fraction of bigger stars)", Range(0, 2)) = 1
        _StarEdgeDark("Outer band fade", Range(0, 1)) = 0.45
        _HeroFraction("Hero star fraction", Range(0, 1)) = 0.25
        _StarCool("Cool star color", Color) = (0.62, 0.86, 1, 1)
        _StarWarm("Warm star color", Color) = (1, 0.92, 0.8, 1)

        [Header(Cosmic features)]
        _SecondaryTint("Secondary veil tint A", Color) = (0.769, 0.141, 0.188, 1)
        _SecondaryTintB("Secondary veil tint B", Color) = (0.576, 0.220, 0.561, 1)
        _SecondaryTintC("Secondary veil tint C", Color) = (0.961, 0.333, 0.365, 1)
        _SecondaryCloud("Secondary veil weight", Range(0, 1)) = 0.7
        _SecondaryBandThin("Veil thinning inside the band", Range(0, 1)) = 0.8
        _ClusterCount("Open clusters", Range(0, 6)) = 1
        _ClusterBoost("Cluster star boost", Range(0, 2)) = 0.8
        _GalaxyCount("Distant galaxies", Range(0, 18)) = 10
        _GalaxyCore("Galaxy core", Color) = (0.976, 0.918, 0.812, 1)
        _GalaxyHalo("Galaxy halo", Color) = (0.0, 0.596, 0.863, 1)
        _GalaxyCoreB("Galaxy core alternate", Color) = (0.580, 0.992, 1.0, 1)
        _GalaxyHaloB("Galaxy halo alternate", Color) = (0.576, 0.220, 0.561, 1)

        [Header(Output)]
        _Exposure("Exposure", Range(0, 4)) = 1
        _PaletteBands("Posterize output (0 = off)", Range(0, 64)) = 0
        _DebugView("Debug view (0 = the picture)", Range(0, 9)) = 0
    }

    SubShader
    {
        Tags
        {
            "RenderType" = "Opaque"
            "Queue" = "Geometry"
            "IgnoreProjection" = "True"
        }

        Pass
        {
            Name "StarfieldBake"

            ZTest Always
            ZWrite Off
            Cull Off
            Blend Off

            HLSLPROGRAM
            #pragma vertex vert
            #pragma fragment frag

            #include "Packages/com.unity.render-pipelines.universal/ShaderLibrary/Core.hlsl"
            #include "ShaderLibrary/IntegerHash.hlsl"

            CBUFFER_START(UnityPerMaterial)
                float4 _FieldDims;
                int _Seed;
                float4 _DeepTop;
                float4 _DeepBottom;
                float _GradientBands;
                float _SkyWashWarp;
                float _SkyWashScale;
                float _NebulaAngle;
                float _NebulaWaveAmp;
                float _NebulaWaveAmp2;
                float _NebulaOffset;
                float _NebulaWidth;
                float _NebulaScale;
                float _NebulaRidgeMix;
                float _NebulaDustScale;
                float _NebulaWarp;
                float _NebulaEdgeWarp;
                float _NebulaTempSplit;
                float _NebulaFloor;
                float _NebulaContrast;
                float _NebulaBands;
                float _NebulaCover;
                float _EdgeBlend;
                float4 _NebulaRamp0;
                float4 _NebulaRamp1;
                float4 _NebulaRamp2;
                float4 _NebulaRamp3;
                float4 _NebulaRamp4;
                float4 _NebulaRamp5;
                float4 _NebulaRamp6;
                float4 _NebulaRamp7;
                float4 _DustTint;
                float _LaneScale;
                float _LaneDepth;
                float _DustQuant;
                float _CavityCount;
                float _CavityRadius;
                float _CavityWobble;
                float _CavityCarve;
                float _CavityShock;
                float _CavityCore;
                float _CavityRim;
                float4 _CavityRimColor;
                float _StarStrength;
                float _StarDensity;
                float _StarSizeMix;
                float _StarEdgeDark;
                float _HeroFraction;
                float4 _StarCool;
                float4 _StarWarm;
                float4 _SecondaryTint;
                float4 _SecondaryTintB;
                float4 _SecondaryTintC;
                float _SecondaryCloud;
                float _SecondaryBandThin;
                float _ClusterCount;
                float _ClusterBoost;
                float _GalaxyCount;
                float4 _GalaxyCore;
                float4 _GalaxyHalo;
                float4 _GalaxyCoreB;
                float4 _GalaxyHaloB;
                float _Exposure;
                float _PaletteBands;
                float _DebugView;
            CBUFFER_END

            struct Attributes
            {
                float4 positionOS : POSITION;
                float2 uv : TEXCOORD0;
            };

            struct Varyings
            {
                float4 positionCS : SV_POSITION;
                float4 screenPos : TEXCOORD0;
            };

            // The band step PixelEngineLit applies to a light value.
            float Bands(float value, float steps)
            {
                return floor(value * steps) / steps;
            }

            float3 Bands(float3 value, float steps)
            {
                return floor(value * steps) / steps;
            }

            // UintHash, Hash01, and WrapLattice come from ShaderLibrary/IntegerHash.hlsl, the same
            // helpers the star layer reads. One hash means a field built at one seed reads the same
            // stars from the bake and from the layer.

            // Value noise on a wrapping integer lattice, in [0, 1]. The octave index is the hash salt,
            // so the four octaves never read the same hash cell.
            float ValueNoise(float2 p, float2 countF, int octave)
            {
                int2 count = (int2)countF;
                int2 lattice = (int2)floor(p);
                float2 f = frac(p);
                f = f * f * (3.0 - 2.0 * f);
                int salt = octave * 7919;
                float a = Hash01(WrapLattice(lattice, count), salt);
                float b = Hash01(WrapLattice(lattice + int2(1, 0), count), salt);
                float c = Hash01(WrapLattice(lattice + int2(0, 1), count), salt);
                float d = Hash01(WrapLattice(lattice + int2(1, 1), count), salt);
                return lerp(lerp(a, b, f.x), lerp(c, d, f.x), f.y);
            }

            // Lattice count for a requested scale: the count is a whole number of cells across the
            // bake target, so the scale a call asks for and the period it wraps at cannot drift.
            float2 CountFor(float scale)
            {
                return max(round(_FieldDims.xy * scale), float2(2.0, 2.0));
            }

            // Filamentary FBM: four octaves of value noise on integer cell counts that double
            // each octave, each octave read either smooth or ridged, 1 - abs(2n - 1), and the mix
            // between the two reads one knob. The smooth octaves carry the cloud mass and the
            // ridged octaves carry the filament wisps, so a full ridge at a small scale reads as
            // chaos rather than as a nebula. The fourth octave carries the finest wisp at a third
            // of the third octave's weight, so the wisps break up without noise-ing the mass.
            // Each octave reads its own hash salt and its own lattice origin. The lattice counts
            // come from CountFor, so the field wraps at the bake target.
            float RidgedFBM(float2 coord, float scale, float mix)
            {
                float sum = 0.0;
                float amp = 0.55;
                float norm = 0.0;
                for (int octave = 0; octave < 4; ++octave)
                {
                    float2 count = CountFor(scale * exp2(octave));
                    float2 origin = float2(0.37 + 1.13 * octave, 0.71 + 0.83 * octave);
                    float n = ValueNoise(coord * (count / _FieldDims.xy) + origin, count, 12 + octave);
                    float ridge = 1.0 - abs(2.0 * n - 1.0);
                    sum += amp * lerp(n, ridge, mix);
                    norm += amp;
                    amp *= 0.5;
                }

                return sum / norm;
            }

            // One star shape on a whole-pixel grid around the star's center, in pixel offsets from
            // that center. Kinds: 0 a single pixel; 1 a three by three cross; 2 a five by five cross
            // with a three by three square in the middle; 3 a seven by seven cross with a three by
            // three square; 4 and 5 the two larger hero layouts, a vertical bar crossed by a stepped
            // diamond. The shape is exact pixels, so a star never grows a soft edge. The band is the
            // pixel ring the texel stands on, and maxBand is the shape's outermost ring, which is
            // what the fade reads.
            float StarCoverage(float2 di, int kind, out float band, out float maxBand)
            {
                float adx = abs(di.x);
                float ady = abs(di.y);
                band = max(adx, ady);
                if (kind == 0)
                {
                    maxBand = 0.0;
                    return step(band, 0.0);
                }

                if (kind == 1)
                {
                    maxBand = 1.0;
                    return max(step(band, 1.0) * step(min(adx, ady), 0.0), 0.0);
                }

                if (kind == 2)
                {
                    maxBand = 2.0;
                    float cross = step(band, 2.0) * step(min(adx, ady), 0.0);
                    float square = step(adx, 1.0) * step(ady, 1.0);
                    return max(cross, square);
                }

                if (kind == 3)
                {
                    maxBand = 3.0;
                    float cross = step(band, 3.0) * step(min(adx, ady), 0.0);
                    float square = step(adx, 1.0) * step(ady, 1.0);
                    return max(cross, square);
                }

                if (kind == 4)
                {
                    maxBand = 5.0;
                    float diamond = step(ady, 2.0) * step(adx, floor(4.0 / (ady + 1.0)));
                    float bar = step(adx, 0.0) * step(ady, 5.0);
                    return max(diamond, bar);
                }

                maxBand = 6.0;
                float diamond5 = step(ady, 3.0) * step(adx, floor(6.0 / (ady + 1.0)));
                float bar5 = step(adx, 0.0) * step(ady, 6.0);
                return max(diamond5, bar5);
            }

            // Stars for one layer, on a lattice that wraps at one bake target. Each cell holds at
            // most one star, placed inside the cell by a hash. A fraction of the field, scaled by
            // the size-mix knob, draws the bigger shapes; the same knob scales the hero fraction,
            // so a low mix leaves almost nothing above one pixel. Every band of a shape fades to a
            // darker color toward its edges, in single-pixel bands, reaching the full fade inside
            // the shape so the bands read at a glance.
            // The layer's stars as one opaque sprite per texel: the color, and the coverage the
            // caller uses to hide what stands behind. One star per cell, and a second on a half-cell
            // offset lattice when the density asks for more than one; the second pass only runs when
            // the density exceeds one.
            float4 StarLayer(float2 field, float cell, float densityFactor, float brightness, int layer)
            {
                float2 countF = max(round(_FieldDims.xy / cell), float2(2.0, 2.0));
                int2 count = (int2)countF;
                float2 cellSize = _FieldDims.xy / countF;
                int salt = _Seed * 31 + layer * 1013904223;
                float density = _StarDensity * densityFactor;

                for (int sub = 0; sub < 2; ++sub)
                {
                    float present = sub == 0 ? min(density, 1.0) : saturate(density - 1.0);
                    if (present <= 0.0)
                    {
                        continue;
                    }

                    float2 p = field / cellSize - float2(sub * 0.5, sub * 0.5);
                    int2 insideLattice = (int2)floor(p);
                    float2 inside = frac(p);

                    // A star's shape reaches past its own lattice cell in either direction, so a
                    // texel asks the whole three by three neighbourhood of cells. The cell whose
                    // star actually covers the texel answers, and a shape never cuts at a cell
                    // boundary. The presence roll gates each candidate first, so the empty cells
                    // cost one hash.
                    float3 best = float3(0.0, 0.0, 0.0);
                    float bestCov = 0.0;
                    for (int dy = -1; dy <= 1; ++dy)
                    {
                        for (int dx = -1; dx <= 1; ++dx)
                        {
                        // The seed shifts every layer's lattice by whole cells, and the shift wraps
                        // inside WrapLattice. Whole-number arithmetic keeps the shift exact at the
                        // top of the seed range, where a float shift lost its fine bits and the
                        // layer fell onto its grid.
                        int2 lattice = WrapLattice(insideLattice + int2(dx, dy) + _Seed * (layer + 1), count);
                        float roll = Hash01(lattice, salt + sub * 17);
                        float star = step(1.0 - present, roll);
                        if (star < 0.5)
                        {
                            continue;
                        }

                        // The size-mix knob sets how many stars draw a bigger shape: the top
                        // fraction draws the largest regular shape and the next fraction draws the
                        // middle one. The rest stay single pixels. The knob scales fractions and
                        // never scales a pixel, and it scales the hero fraction with them.
                        float sizeRoll = Hash01(lattice, salt + 3);
                        float p3 = 0.10 * _StarSizeMix;
                        float p2 = 0.25 * _StarSizeMix;
                        int kind = sizeRoll < p3 ? 2 : (sizeRoll < p2 + p3 ? 1 : 0);
                        float heroRoll = Hash01(lattice, salt + 29);

                        // Large stars never sit beside each other: a cell that rolls a large or
                        // hero shape demotes to a single pixel when any of its eight neighbour
                        // cells holds a large star, so every big star reads alone, the skip
                        // treatment the stratified galaxy azimuths already carry.
                        float heroFrac = _HeroFraction * _StarSizeMix;
                        if (kind > 0 || heroRoll < heroFrac)
                        {
                            bool neighbourLarge = false;
                            for (int ny = -1; ny <= 1; ++ny)
                            {
                                for (int nx = -1; nx <= 1; ++nx)
                                {
                                    if (nx == 0 && ny == 0)
                                    {
                                        continue;
                                    }
                                    int2 nl = WrapLattice(lattice + int2(nx, ny), count);
                                    if (step(1.0 - present, Hash01(nl, salt + sub * 17)) < 0.5)
                                    {
                                        continue;
                                    }
                                    if (Hash01(nl, salt + 3) < p2 + p3 || Hash01(nl, salt + 29) < heroFrac)
                                    {
                                        neighbourLarge = true;
                                        break;
                                    }
                                }
                                if (neighbourLarge)
                                {
                                    break;
                                }
                            }
                            if (neighbourLarge)
                            {
                                kind = 0;
                                heroRoll = 0.0;
                            }
                        }

                        // Heroes ride the second roll, so they spread over the strip instead of
                        // clustering, and a third roll picks which of the three hero shapes a
                        // hero wears.
                        float hero = step(1.0 - heroFrac, heroRoll);
                        kind = (int)lerp((float)kind, 3.0 + floor(Hash01(lattice, salt + 31) * 3.0), hero);
                        kind = min(kind, 5);

                        float2 center = float2(Hash01(lattice, salt + 7), Hash01(lattice, salt + 13));
                        float2 delta = (inside - float2(dx, dy) - center) * cellSize;
                        float2 di = float2(round(delta.x), round(delta.y));

                        float band;
                        float maxBand;
                        float cov = StarCoverage(di, kind, band, maxBand) * star;
                        if (cov > bestCov)
                        {
                            bestCov = cov;
                            // Each single-pixel band toward the edges fades to a darker color: the
                            // core carries the tint, and the fade reaches its full depth inside the
                            // shape so the bands read without a close look.
                            float3 tint = lerp(_StarCool.rgb, _StarWarm.rgb, step(0.55, frac(roll * 13.0)));
                            best = lerp(tint, tint * _StarEdgeDark,
                                saturate(band / max(maxBand * 0.45, 1.0))) * brightness;
                        }
                        }
                    }

                    if (bestCov > 0.0)
                    {
                        return float4(best, bestCov);
                    }
                }

                return float4(0.0, 0.0, 0.0, 0.0);
            }

            Varyings vert(Attributes attributes)
            {
                Varyings varyings;
                varyings.positionCS = TransformObjectToHClip(attributes.positionOS.xyz);
                varyings.screenPos = ComputeScreenPos(varyings.positionCS);
                return varyings;
            }

            float4 frag(Varyings varyings) : SV_Target
            {
                float2 bakeUv = varyings.screenPos.xy / varyings.screenPos.w;

                // One texel is one field pixel, so the texel index is the field position. The lattice
                // wrap keeps the seam invisible at the target's edges.
                float2 fieldDims = max(_FieldDims.xy, float2(1.0, 1.0));
                float2 field = floor(bakeUv * fieldDims) + 0.5;
                float2 centered = field - fieldDims * 0.5;

                const float degreesToRadians = 0.017453292519949215;
                const float tau = 6.283185307179586;

                // Deep space: the vertical tone, bent by a coarse wrapped noise wash so no horizontal
                // ruler stripes span the sky. Both wash octaves read periodic lattices, so the bend
                // joins the strip's right edge to its left.
                float2 washCount = CountFor(_SkyWashScale);
                float2 washUv = field * (washCount / fieldDims);
                float wash = ValueNoise(washUv + 3.7, washCount, 8);
                float washFine = ValueNoise(washUv * 2.0 + 9.1, max(washCount * 2.0, 2.0), 9);
                float washTone = (wash - 0.5) * 0.7 + (washFine - 0.5) * 0.3;
                // The tone is not clamped: saturating it before the band step flattened every row
                // the wash pushed past an endpoint into one band, and a column read of a baked
                // atlas found two 124-pixel plateaus at the sky's ends. Unclamped, the bands keep
                // stepping to the edges and the sky reads as one field of steps.
                float gradientTone = Bands(0.5 - centered.y / fieldDims.y
                    + washTone * _SkyWashWarp / fieldDims.y, _GradientBands);

                // BG11c regions: a very low-frequency wrapped noise over the azimuth gives the
                // star field busy and quiet regions, so rotating reveals crowded stretches and
                // quiet ones. The region touches the stars and the clusters, not the nebula: the
                // nebula read fine as it was.
                float2 regionCount = CountFor(0.00052);
                float region = ValueNoise(field * (regionCount / _FieldDims.xy) + 13.0, regionCount, 31);
                float3 color = lerp(_DeepTop.rgb, _DeepBottom.rgb, gradientTone);
                float3 deepColor = color;

                // Nebula spine: a great-circle wave, the strip fraction's sine, so the band's center
                // line wraps at the strip width. The phase knob shifts the wave, and the second
                // harmonic bends it at twice the frequency. The distance across the band is the
                // vertical gap to that wave.
                float phase = _NebulaAngle * degreesToRadians;
                float x01 = field.x / fieldDims.x;
                float yCenter = _NebulaOffset
                    + _NebulaWaveAmp * sin(tau * x01 + phase)
                    + _NebulaWaveAmp2 * sin(2.0 * tau * x01 + 2.0 * phase + 1.7);
                float across = centered.y - yCenter;

                float2 warpSource = (centered + 17.3) * (CountFor(_NebulaScale * 0.35) / fieldDims);
                float2 warp = (float2(ValueNoise(warpSource, CountFor(_NebulaScale * 0.35), 4),
                                      ValueNoise(warpSource + 11.7, CountFor(_NebulaScale * 0.35), 5)) - 0.5)
                    * _NebulaWarp;

                float2 bandCount = CountFor(_NebulaScale * 0.2);
                float bandWidth = _NebulaWidth * (1.0 + _NebulaWarp * 0.02 *
                    (ValueNoise(centered * (bandCount / fieldDims) - 5.1, bandCount, 6) - 0.5));
                // The band edge wanders on its own wrapped noise: the across-band distance shifts
                // before the mask reads it, so the band's borders snake instead of tracing one
                // smooth function of the spine, and the skirt follows the same shift so the falloff
                // stays hugging the edge.
                float2 edgeCount = CountFor(_NebulaScale * 0.12);
                float edgeWarp = (ValueNoise(centered * (edgeCount / fieldDims) + 21.7, edgeCount, 14) - 0.5)
                    * _NebulaEdgeWarp;
                // The brown body's outer edge read as long continuous blocky strips: the mask's
                // iso-contours run parallel to the spine. A finer breakup warp, weighted to the
                // outer edge where the brown meets the sky, breaks those contours into lobes and
                // inlets. The weight falls to zero inside the band, so the interior keeps its
                // standing shape.
                float2 edgeBreakCount = CountFor(_NebulaScale * 0.5);
                float bandAcrossBase = across + edgeWarp;
                float edgeProx = saturate(abs(bandAcrossBase) / max(bandWidth, 1.0));
                float edgeBreak = (ValueNoise(centered * (edgeBreakCount / fieldDims) + 47.3,
                    edgeBreakCount, 16) - 0.5)
                    * _NebulaEdgeWarp * 1.3 * edgeProx * edgeProx;
                float bandAcross = bandAcrossBase + edgeBreak;
                float bandMask = saturate(1.0 - abs(bandAcross) / max(bandWidth, 1.0));
                bandMask = bandMask * bandMask * (3.0 - 2.0 * bandMask);

                // BG13b strip shape: a broad, low-frequency fold field shapes the band's gas into a
                // few folds with long dark gaps and strands that follow the strip. The field reads
                // periodic coordinates along the strip and across the spine's curved center line,
                // with integer lattice counts, so features run several times longer along the strip
                // than across it and the strip's right edge still sits beside its left. A second
                // octave at twice the counts breaks the even rhythm. The seed shifts both octaves'
                // hash salts, so each seed lays its own folds instead of every seed carving the same
                // gaps. The gate reads the field in two tiers. A narrow smoothstep near the field's
                // low tail carves a few long dark openings, and a gentle tier over the rest keeps a
                // floor at 0.78, so a quiet stretch dims a little. The gate never scales the
                // density itself: a uniform density scale drops whole steps of the density band
                // quantization and drags bright gas down the ramp into flat brown, so the gate
                // fades the finished gas toward the sky instead, which changes the picture only
                // where the field runs low and leaves the passing gas's plateaus exactly as they
                // were. The field opens the skirt and
                // fades the gas — the two contributions that painted the flat brown base — and
                // bends the detail sample so the existing filaments follow the folds instead of
                // adding a new fine octave. The band mask and the density themselves stay
                // untouched, so the cavity rim's gas
                // gate, the dust lane, the veil thinning, and the star cut all read the same mask
                // they always did. The nadir pass takes no strip shape: the gate drops to zero
                // there and the top-down cell keeps its smooth haze.
                float stripGate = step(0.001, _StarStrength);
                float2 foldCount = max(round(_FieldDims.xy * float2(0.0014, 0.012)), float2(2.0, 2.0));
                float2 foldUv = float2(field.x, across) * (foldCount / _FieldDims.xy);
                int foldSalt = 81 + _Seed * 13;
                float foldMass = 0.62 * ValueNoise(foldUv + float2(5.3, 2.9), foldCount, foldSalt)
                    + 0.38 * ValueNoise(foldUv * 2.0 + float2(11.1, 7.7), max(foldCount * 2.0, 2.0), foldSalt + 1);
                float foldCarve = smoothstep(0.44, 0.56, foldMass);
                float foldQuiet = 0.78 + 0.22 * smoothstep(0.58, 0.92, foldMass);
                float stripShape = foldCarve * foldQuiet;
                float stripShapeGate = lerp(1.0, stripShape, stripGate);
                float stripDebug = foldMass;

                // The ramp the nebula color walks: eight palette stops, dense edge to bright core.
                float3 ramp[8];
                ramp[0] = _NebulaRamp0.rgb;
                ramp[1] = _NebulaRamp1.rgb;
                ramp[2] = _NebulaRamp2.rgb;
                ramp[3] = _NebulaRamp3.rgb;
                ramp[4] = _NebulaRamp4.rgb;
                ramp[5] = _NebulaRamp5.rgb;
                ramp[6] = _NebulaRamp6.rgb;
                ramp[7] = _NebulaRamp7.rgb;

                // The band's edge blends into the sky: a wide skirt of the ramp's edge color,
                // quantized to two steps, so the boundary reads as a falloff instead of a cut.
                // A picture read called the band edges too contrast-y against the sky.
                float skirt = saturate(1.0 - abs(bandAcross) / max(bandWidth * 2.6, 1.0));
                skirt = skirt * skirt * (3.0 - 2.0 * skirt);
                // The strip shape opens the skirt where the fold field runs low, so the wide edge
                // color breaks into the same gaps as the gas instead of drawing one continuous
                // brown strip behind it.
                skirt *= lerp(1.0, stripShapeGate, 0.85);
                color = lerp(color, ramp[0], Bands(skirt * _EdgeBlend, 2.0));

                // BG11c-2: the secondary veil covers the whole strip like the band's own gas at
                // background scale: the same filament language at several times the band's feature
                // size, spread across the whole sky, and paler than the band so it reads as a
                // background fixture instead of a second nebula. The veil thins where the band
                // stands and hides the stars beneath it at its own density.
                // The domain warp: two wrapped noise channels shift the sample before the mass
                // reads it, so the clouds lose the round blob read of a plain noise threshold and
                // gain the feathery, wind-carved edges of the band's own gas.
                float2 veilWarpCount = CountFor(0.008);
                float2 veilWarp = (float2(
                    ValueNoise(field * (veilWarpCount / _FieldDims.xy) + 17.3, veilWarpCount, 56),
                    ValueNoise(field * (veilWarpCount / _FieldDims.xy) + 27.9, veilWarpCount, 57)) - 0.5) * 60.0;
                float2 veilField = field + veilWarp;
                // The mass stacks five cloud layers, one ridged filament field at each scale, and
                // the weights fall as the scales rise: the coarse layers carry the cloud's shape
                // and each finer layer breaks the edge of the layer below it. Every scale stays
                // coarser than the band's own detail scale, so the clouds read larger than the
                // band's filaments at every octave.
                float veilMass = RidgedFBM(veilField, 0.004, 0.35) * 0.34
                    + RidgedFBM(veilField, 0.007, 0.35) * 0.26
                    + RidgedFBM(veilField, 0.012, 0.35) * 0.18
                    + RidgedFBM(veilField, 0.020, 0.35) * 0.13
                    + RidgedFBM(veilField, 0.032, 0.45) * 0.09;
                // A wide smoothstep ramp over the mass's own span: the cloud's edge fades across
                // a broad band of mass values, so the fringe reads as haze rather than a hard cut.
                float veil = smoothstep(0.47, 0.64, veilMass);
                veil *= 1.0 - _SecondaryBandThin * bandMask;
                // BG13c: the veil quantizes to flat plateaus, the same treatment the dust
                // silhouettes take, so the gas reads as stepped slabs instead of one smooth wash.
                // The quantization lands before the occluder folds it in, so the star hiding
                // steps on the same plateaus the color draws on.
                veil = floor(veil * 3.0 + 0.5) / 3.0;
                float veilOcclusion = veil * 0.35;

                // BG13c: the veil composites over the sky and behind the nebula band and the
                // stars: the band draws over the clouds, so the band's gas reads in front of the
                // fixture, and a star in front of the veil keeps its own color.
                // The veil's color grows out of the sky's own top color: the base brightens one
                // step off _DeepTop, and each plateau climbs one more step, so the clouds always
                // sit inside the family the seed's sky already carries — a blue sky grows blue
                // clouds, a teal sky teal ones. The steps climb from the outer plateau to the
                // inner one, so the cloud's core reads as the brightest gas of the fixture. The
                // cover steps with the plateau too, so each band lands heavier than the one below
                // and the stepping reads across the whole cloud. The covers stay low enough that
                // the sky and the stars read through every band: the clouds outline themselves
                // without overwhelming the picture.
                // The veil still hides the stars through the occluder
                // above, but it never tints over them: a star in front of the veil keeps its own
                // color, which is how the star field reads as the front layer.
                float veilBand = floor(veil * 3.0 + 0.5);
                // The gain scales the color, so hue and saturation stay the family's own: a navy
                // sky grows navy clouds, a teal sky teal ones. A lift toward a pale color instead
                // desaturated every family into the same gray.
                float veilGain = 1.6 + 0.6 * (veilBand - 1.0);
                float3 veilTint = _DeepTop.rgb * veilGain;
                color = lerp(color, veilTint, step(0.5, veilBand) * (0.16 + 0.10 * veilBand));

                // The detail follows the fold field: the sample shifts across the band with the
                // fold mass, so the ridged filaments bend along the folds instead of tracing their
                // own independent contours over the shaped base.
                float2 foldBend = float2(0.0, (foldMass - 0.5) * 24.0) * stripGate;
                float detail = RidgedFBM(centered + warp + foldBend, _NebulaScale, _NebulaRidgeMix);
                detail = saturate((detail - _NebulaFloor) * _NebulaContrast);

                // The lane is a ridge in a warped ridged field carved out of the density where the
                // ridge stands, and it tints the occluded edge toward the warm umber silhouette
                // before the density drops to deep space. Its lattice reads the field's own
                // periodic coordinates, so the lane wraps at the strip width instead of diverging
                // across the seam.
                // Ionization cavities: seeded pockets carved into the band's gas. Each pocket's
                // center rides the spine wave with a small jitter, so a wall never floats in empty
                // sky. The wall runs on a two-octave domain warp of the radial coordinate, so it
                // breaks out of a circle in every direction, and the carve noise scales the radius
                // into lobes. One side of each pocket carries the shock: the rim stands bright and
                // full downstream, where the pocket's expansion meets fresh gas, and fades to
                // nothing upstream, where it opens into space. A filament noise breaks the cliff so
                // it reads in chunks instead of one unbroken circle, and a gas gate holds the wall
                // inside the band's gas. The pocket works on the band's own density: the core
                // subtracts gas and the rim adds a noisy boost, so the compression reads inside
                // the nebula instead of drawing a ring over it. The nadir pass carries no crisp
                // walls: the rim widens and dims so the top-down cell stays soft haze.
                float coreAcc = 0.0;
                float rimAcc = 0.0;
                float2 cavPos[3];
                float cavRad[3];
                int cavityCount = (int)_CavityCount;
                float2 wobbleCount = CountFor(0.02);
                float2 carveCount = CountFor(0.012);
                float2 breakCount = CountFor(0.06);
                float nadir = 1.0 - step(0.001, _StarStrength);
                float rimWidth = lerp(0.30, 0.9, nadir);
                for (int c = 0; c < 3; ++c)
                {
                    if (c >= cavityCount)
                    {
                        break;
                    }

                    // The pocket anchors to the spine: its center sits on the band's center line
                    // with a small jitter across the band's width.
                    float jitter = (Hash01(int2(c, _Seed), 77) - 0.5) * _NebulaWidth;
                    float2 center = float2(
                        Hash01(int2(c, _Seed), 71) * _FieldDims.x,
                        yCenter + 0.5 * _FieldDims.y + jitter);
                    float radius = max(_CavityRadius * _FieldDims.y * (0.7 + 0.6 * Hash01(int2(c, _Seed), 79)), 8.0);
                    cavPos[c] = center;
                    cavRad[c] = radius;
                    float2 delta = field - center;
                    delta.x -= round(delta.x / _FieldDims.x) * _FieldDims.x;

                    // The shock direction comes first: the domain warp and the bubble offset read
                    // it.
                    float shockAngle = Hash01(int2(c, _Seed), 83) * tau;
                    float2 shockDir = float2(cos(shockAngle), sin(shockAngle));

                    // The 2D domain warp: two noise channels shift the radial coordinate on both
                    // axes at two octaves, so the wall runs in lobes, inlets, and hooks in every
                    // direction instead of a wobbled circle.
                    float2 warpSource = field * (wobbleCount / _FieldDims) + float2(c * 5.7, 1.7);
                    float2 wallWarp = float2(
                        ValueNoise(warpSource, wobbleCount, 40 + c),
                        ValueNoise(warpSource + 7.9, wobbleCount, 42 + c)) - 0.5;
                    wallWarp += (float2(
                        ValueNoise(warpSource * 2.0 + 3.1, max(wobbleCount * 2.0, 2.0), 45 + c),
                        ValueNoise(warpSource * 2.0 + 11.3, max(wobbleCount * 2.0, 2.0), 46 + c)) - 0.5) * 0.5;
                    delta += wallWarp * radius * _CavityWobble * 0.9;

                    // The density carve: a second wrapped noise field scales the radial distance,
                    // so the pocket reads as gas the density field carved rather than a punched
                    // hole.
                    float carve = 1.0 + (ValueNoise(field * (carveCount / _FieldDims) + float2(3.3, 8.8) + c * 1.9, carveCount, 60 + c) - 0.5)
                        * _CavityCarve * 1.4;

                    float2 unit = delta / radius;
                    // The shock term clamps to one radius: the raw dot product runs unbounded far
                    // from the pocket, and an unclamped downstream stretch shrinks the distance
                    // across half the sky, so the pocket grows into columns of blobs instead of a
                    // wall around one pocket.
                    float along = clamp(dot(unit, shockDir), -1.0, 1.0);
                    float stretch = max(1.0 + _CavityShock * 0.5 * along, 0.5);
                    float dist = length(unit) / max(carve, 0.2) / stretch;

                    // The bubble rides the calm side, offset opposite the shock direction, so it
                    // never sits centered in the wall it lights.
                    float2 coreDelta = delta + shockDir * radius * _CavityShock * 0.30;
                    float coreDist = length(coreDelta / radius) / max(carve, 0.2);
                    coreAcc = max(coreAcc, 1.0 - smoothstep(0.45, 0.80, coreDist));

                    // The rim stands where the wall crosses one, weighted by the side: full
                    // downstream, thinning to nothing upstream, where the pocket opens into space.
                    // The filament noise breaks the cliff into chunks, and the gas gate holds the
                    // wall inside the band's gas.
                    float wall = saturate(1.0 - abs(dist - 1.0) / max(rimWidth * stretch, 0.05));
                    float side = smoothstep(-0.85, 0.35, along);
                    float fil = ValueNoise(field * (breakCount / _FieldDims) + float2(c * 2.3, 9.1), breakCount, 48 + c);
                    float rimThis = wall * (0.12 + 0.88 * side) * (0.35 + 0.65 * fil);
                    rimAcc = max(rimAcc, rimThis * smoothstep(0.1, 0.5, bandMask));
                }

                float laneNoise = RidgedFBM(centered + warp * 0.5, _LaneScale * _NebulaDustScale * 0.5, _NebulaRidgeMix);
                float lane = saturate((1.0 - abs(laneNoise * 2.0 - 1.0)) * 2.6 - 1.3) * bandMask;

                // The lane reads as occlusion: the color beneath it, darkened less and carrying a
                // brightened umber, so the dust reads as a warm brown pillar at a readable weight.
                // A gamut read called the dust missing or too thin on most seeds: the ridge crest
                // was narrow, the silhouette too dark against dark pockets, and the umber too shy.
                // The dust weight quantizes to flat plateaus, so the pillar carries stepped tones
                // like the sky's own bands instead of one smooth gradient.
                float dust = saturate(lane * _LaneDepth);
                if (_DustQuant > 0.5)
                {
                    float dustSteps = max(_DustQuant, 2.0);
                    dust = floor(dust * dustSteps + 0.5) / dustSteps;
                }
                float3 silhouette = lerp(color * 0.45, _DustTint.rgb, 0.7);
                color = lerp(color, silhouette, dust);

                // The cavity compresses the band's own gas: the core subtracts density inside the
                // pocket, and the rim adds a stepped boost where the wall stands against fresh gas.
                // The stepped ionization rim: the rim's visible contribution quantizes to discrete
                // levels before it draws anywhere. The smooth rim shape — the warped wall, the shock
                // side, the filament breakup, the gas gate — crosses two thresholds that pick the
                // level: the shoulder covers the wall's skirt, the crest a narrower, dimmer band at
                // the wall's heart, and a sparse fine noise opens rare small knots inside the crest
                // alone. The support weights and the output weights tune apart from each other: the
                // thresholds sit high and the level weights sum to 0, 0.16, 0.46, and 0.68, so the
                // rim adds a dim shoulder, a narrow less intense crest, and occasional knots instead
                // of a broad blob. The level then draws on the
                // density boost below and on the rim tint further down, so every route the rim draws
                // on lands on the same plateaus, while the base gas, the ramp walk, and the final
                // color stay continuous. The nadir pass keeps a smooth rimAcc density and tint path
                // untouched — the stepped weights draw only on the yaw strip — so the top-down cell
                // stays a smooth soft haze.
                float rimShoulder = step(0.24, rimAcc);
                float rimCrest = step(0.52, rimAcc);
                float2 knotCount = max(breakCount * 3.0, float2(2.0, 2.0));
                float knotNoise = ValueNoise(field * (knotCount / _FieldDims) + float2(63.1, 21.7), knotCount, 74);
                float rimKnot = rimCrest * step(0.90, knotNoise);
                float rimLevel = rimShoulder * 0.16 + rimCrest * 0.30 + rimKnot * 0.22;
                float rimBoostStepped = rimLevel * detail * _CavityRim * 1.8;
                float rimBoostSmooth = rimAcc * detail * _CavityRim * 1.8 * lerp(1.0, 0.45, nadir);
                float rimBoost = rimBoostSmooth * nadir + rimBoostStepped * (1.0 - nadir);
                float density = saturate(detail * bandMask - lane * _LaneDepth
                    - coreAcc * _CavityCore * lerp(1.0, 0.3, nadir))
                    + rimBoost;

                // The nebula color walks the ramp: the density sets the position along the eight
                // stops and the color blends between the two stops around it, so the band flows in
                // the palette family. The coverage reads the quantized tone, so the band's edge
                // still steps.
                // The temperature split: a broad wrapped noise over the sky re-ranges how far each
                // region walks the ramp. Hot regions run the full walk to the bright core, cold
                // regions top out at a mid stop, so one band carries warm and cool stretches
                // instead of one uniform ramp everywhere.
                float2 tempCount = CountFor(0.0011);
                float tempNoise = ValueNoise(field * (tempCount / fieldDims) + 33.1, tempCount, 55);
                float segSpan = lerp(7.0, lerp(4.5, 7.0, tempNoise), _NebulaTempSplit);
                float t = saturate(density);
                float seg = t * segSpan;
                int stop = (int)floor(seg);
                float stopFrac = seg - (float)stop;
                int nextStop = min(stop + 1, 7);
                float3 nebula = lerp(ramp[stop], ramp[nextStop], stopFrac);
                float tone = Bands(density, _NebulaBands);
                // Feather the brown body's outer edge: a smooth copy of the raw density adds a
                // faint band color where the stepped tone has not landed yet, weighted to the
                // edge, so the boundary fades into the sky instead of cutting on a plateau ring.
                float edgeFeather = saturate(density) * edgeProx * 0.32;
                // The strip shape fades the finished gas toward the sky where the fold field runs
                // low, so the carved openings and the quiet stretches open through the brown base
                // without re-stepping the density's bands anywhere. The fade depth grows only as
                // the gate drops below one, and the density protects the gas: a smoothstep over
                // the low half of the density span fades the weight from the full depth down to a
                // small floor, so the flat low-density base and the skirt open all the way while
                // mid-density filaments and the bright core keep most of their authored blend even
                // inside a carved stretch. A linear falloff thinned the mid-density filaments
                // about as much as the base, which dimmed blue strands over an unchanged brown
                // field; the smooth floor at 0.15 keeps the middle of the density range alive and
                // leaves a gap opening the base instead of deleting the band.
                float nebulaBlend = saturate(tone * _NebulaCover * 1.4
                    + edgeFeather * (1.0 - tone * _NebulaCover * 1.4));
                float densityProtect = smoothstep(0.15, 0.55, saturate(density));
                float stripFade = (1.0 - stripShapeGate)
                    * (1.0 - 0.85 * densityProtect) * stripGate;
                color = lerp(color, nebula, nebulaBlend * (1.0 - stripFade));
                // The compressed wall tips warm: the stepped rim level leans the band's own color
                // toward the pocket's ionization tint, so the shock cliff reads warm where the gas
                // compresses without drawing a separate ring over the nebula. The tint reads the
                // same stepped level the density boost draws on, with its own lower output weight
                // tuned apart from the density's, so the tint plateaus land under the density's and
                // a knot tints warmest where it burns brightest. The nadir pass takes the original
                // smooth tint path unchanged.
                float rimTintStepped = saturate(rimLevel * detail * _CavityRim * 0.35);
                float rimTintSmooth = saturate(rimBoostSmooth) * 0.45;
                float rimTint = rimTintSmooth * nadir + rimTintStepped * (1.0 - nadir);
                color = lerp(color, _CavityRimColor.rgb, rimTint);

                // BG11c: open star clusters. Soft pockets where the star layers run denser and
                // brighter, so rotating the strip reveals crowded regions between the quiet ones.
                float clusterBoost = 0.0;
                int clusterCount = (int)_ClusterCount;
                for (int c = 0; c < 6; ++c)
                {
                    if (c >= clusterCount)
                    {
                        break;
                    }

                    // The pocket rides the band's spine at its own azimuth, with a small jitter,
                    // so a cavity sits within the strip instead of floating above it.
                    float jitter = (Hash01(int2(c, _Seed), 103) - 0.5) * 0.10 * _FieldDims.y;
                    float2 center = float2(Hash01(int2(c, _Seed), 101) * _FieldDims.x,
                        yCenter + 0.5 * _FieldDims.y + jitter);
                    float radius = 60.0 + 60.0 * Hash01(int2(c, _Seed), 107);
                    float2 delta = field - center;
                    delta.x -= round(delta.x / _FieldDims.x) * _FieldDims.x;
                    float clusterD = length(delta) / radius;
                    clusterBoost = max(clusterBoost, 1.0 - smoothstep(0.4, 1.0, clusterD));
                }
                clusterBoost *= (0.4 + 1.2 * region);

                // BG11c occlusion and crowding, read before the star sum: clouds and nebula gas
                // hide stars, galaxies crowd them. The galaxy visuals still draw on top of the
                // stars afterwards, so a crowded galaxy reads as a galaxy, not as a star field.
                float occluder = saturate(tone * _NebulaCover * 1.4 + veilOcclusion);
                float galaxyBoost = 0.0;
                float spiralBoost = 0.0;
                int galaxyCount = (int)_GalaxyCount;
                float2 gPos[18];
                float gTilt[18];
                float gRad[18];
                for (int g = 0; g < 18; ++g)
                {
                    if (g >= galaxyCount)
                    {
                        break;
                    }

                    // BG13d stratification: the azimuth draws from five bands, and each galaxy
                    // lands in its band with a jitter, so the galaxy field reads as strata spread
                    // across the sky instead of two random clumps at the poles.
                    const float galaxyStrata = 5.0;
                    float bandRoll = Hash01(int2(g, _Seed), 137);
                    float stratum = floor(bandRoll * galaxyStrata);
                    float gy = (stratum + 0.5) / galaxyStrata
                        + (Hash01(int2(g, _Seed), 139) - 0.5) * (0.5 / galaxyStrata);
                    float2 gpos = float2(Hash01(int2(g, _Seed), 121) * _FieldDims.x, gy * _FieldDims.y);
                    // Cavity avoidance: a galaxy landing inside a pocket's safety ring steps off
                    // the ring's outer edge on the vertical, so no galaxy sits in an ionization
                    // bubble or on its shock wall.
                    for (int c = 0; c < 3; ++c)
                    {
                        if (c >= cavityCount)
                        {
                            break;
                        }

                        float2 away = gpos - cavPos[c];
                        away.x -= round(away.x / _FieldDims.x) * _FieldDims.x;
                        float safe = cavRad[c] * 1.45;
                        if (length(away) < safe)
                        {
                            float side = away.y >= 0.0 ? 1.0 : -1.0;
                            gpos.y = cavPos[c].y + side * safe;
                            gpos.y = gpos.y - floor(gpos.y / _FieldDims.y) * _FieldDims.y;
                        }
                    }

                    gPos[g] = gpos;
                    // The scale varies widely: the square of the roll keeps most galaxies small
                    // and lets a few run large.
                    float gScale = Hash01(int2(g, _Seed), 127);
                    gRad[g] = 6.0 + 24.0 * gScale * gScale;
                    gTilt[g] = Hash01(int2(g, _Seed), 129) * 3.14159;
                    float2 delta = field - gPos[g];
                    delta.x -= round(delta.x / _FieldDims.x) * _FieldDims.x;
                    float2 rot = float2(delta.x * cos(gTilt[g]) - delta.y * sin(gTilt[g]),
                        delta.x * sin(gTilt[g]) + delta.y * cos(gTilt[g]));
                    float t = length(rot / float2(1.0, 1.6)) / gRad[g];
                    galaxyBoost = max(galaxyBoost, 1.0 - smoothstep(0.4, 1.2, t));
                    // The arm crest of the same phase the draw uses, faded out past mid radius:
                    // it gates a fine-lattice star pass, so stars cluster along the arms while the
                    // general field stays exactly as the rest of the sky left it.
                    float sAngle = atan2(rot.y, rot.x);
                    float armThin = smoothstep(0.45, 0.9, 0.5 + 0.5 * sin(2.0 * sAngle + t * 9.0));
                    float footprint = 1.0 - smoothstep(0.75, 1.0, t);
                    spiralBoost = max(spiralBoost, armThin * footprint);
                }

                // Three star layers, slow and dense far away, fast and sparse near the camera.
                // Clusters and galaxies crowd them; clouds and nebula gas hide them.
                // The nebula band hides its stars: deep in the band the density falls to a tenth,
                // and across the band edge, where the mask crosses half, it falls to seven
                // tenths. Outside the band the factor is one and the sky keeps its rate.
                float bandStarCut = 1.0 - 0.9 * bandMask * bandMask;
                float4 star0 = StarLayer(field, 22.0, 1.0 * (1.0 + clusterBoost) * (0.45 + 1.1 * region) * bandStarCut, 0.40 * (1.0 + 0.5 * clusterBoost) * (1.0 + 0.5 * galaxyBoost), 0);
                float4 star1 = StarLayer(field, 18.0, 0.8 * (1.0 + clusterBoost) * (0.45 + 1.1 * region) * bandStarCut, 0.65 * (1.0 + 0.5 * clusterBoost) * (1.0 + 0.5 * galaxyBoost), 1);
                float4 star2 = StarLayer(field, 15.0, 0.55 * (1.0 + clusterBoost) * (0.45 + 1.1 * region) * bandStarCut, 1.0 * (1.0 + 0.5 * clusterBoost) * (1.0 + 0.5 * galaxyBoost), 2);
                // The spiral star pass: a fine lattice whose presence is gated by the arm crest, so
                // stars trace each galaxy's arms and stand nowhere else. The general field above is
                // untouched, which is how the clustering raises without raising the density.
                float4 star3 = StarLayer(field, 7.0, spiralBoost * 0.9, 0.85, 3);
                // Stars are opaque sprites: a star in front hides the star behind it, so two stars
                // landing on one spot read as depth instead of one fused bright glyph.
                float3 stars = star0.rgb;
                stars = lerp(stars, star1.rgb, star1.a);
                stars = lerp(stars, star2.rgb, star2.a);
                stars = lerp(stars, star3.rgb, star3.a);
                stars *= 1.0 - 0.7 * occluder;

                color += stars * _StarStrength;

                // BG11c: distant pixel galaxies draw on top of the stars: a bright core, a two-arm
                // spiral with a tighter turn, and a quantized outer halo, away from the nebula
                // spine. Each galaxy picks its own core and halo from the pair the recipe authored,
                // so one strip carries warm and cool galaxies side by side.
                for (int g = 0; g < 18; ++g)
                {
                    if (g >= galaxyCount)
                    {
                        break;
                    }

                    float2 delta = field - gPos[g];
                    delta.x -= round(delta.x / _FieldDims.x) * _FieldDims.x;
                    float2 rot = float2(delta.x * cos(gTilt[g]) - delta.y * sin(gTilt[g]),
                        delta.x * sin(gTilt[g]) + delta.y * cos(gTilt[g]));
                    float t = length(rot / float2(1.0, 1.6)) / gRad[g];
                    float core = saturate((0.35 - t) * 3.0);
                    float angle = atan2(rot.y, rot.x);
                    float arms = 0.5 + 0.5 * sin(2.0 * angle + t * 9.0);
                    float halo = Bands(saturate((1.0 - t) * 1.2), 3.0);
                    float3 coreColor = lerp(_GalaxyCore.rgb, _GalaxyCoreB.rgb,
                        step(0.5, Hash01(int2(g, _Seed), 131)));
                    float3 haloColor = lerp(_GalaxyHalo.rgb, _GalaxyHaloB.rgb,
                        step(0.5, Hash01(int2(g, _Seed), 133)));
                    float3 galaxy = coreColor * Bands(core, 4.0)
                        + haloColor * halo * arms * 0.7;
                    color += galaxy * _StarStrength;
                }

                // The debug views answer one intermediate as color, so a probe reads the picture's
                // own stages instead of guessing at them: 1 the gradient tone, 2 the band mask, 3
                // the density, 4 the coverage tone, 5 the star sum, 6 the deep-space color before
                // the nebula and the dust touch it, 7 the veil's quantized plateau weight, and
                // 8 the stepped rim level the density boost and the rim tint draw on, and 9 the
                // strip's raw fold mass before the carve and quiet tiers, dark where the field runs
                // low. Zero answers the picture whole.
                if (_DebugView > 0.5)
                {
                    float3 view = float3(0.0, 0.0, 0.0);
                    if (_DebugView < 1.5) { view = float3(gradientTone, gradientTone, gradientTone); }
                    else if (_DebugView < 2.5) { view = float3(bandMask, bandMask, bandMask); }
                    else if (_DebugView < 3.5) { view = float3(density, density, density); }
                    else if (_DebugView < 4.5) { view = float3(tone, tone, tone); }
                    else if (_DebugView < 5.5) { view = saturate(stars); }
                    else if (_DebugView < 6.5) { view = deepColor; }
                    else if (_DebugView < 7.5) { view = float3(veil, veil, veil); }
                    else if (_DebugView < 8.5) { view = float3(rimLevel, rimLevel, rimLevel); }
                    else { view = float3(stripDebug, stripDebug, stripDebug); }
                    return float4(view, 1.0);
                }

                color = saturate(color) * _Exposure;

                // Off by default: a final posterize snaps the summed result onto a coarse palette.
                // It runs in encoded space: in linear space the deep-space tones sit near 0.01,
                // and a floor over coarse band steps zeroes every tone below one step, which
                // blacked out the whole sky on the seeds that drew a posterize count.
                if (_PaletteBands > 0.5)
                {
                    float3 encoded = pow(saturate(color), 1.0 / 2.2);
                    encoded = Bands(encoded, _PaletteBands);
                    color = pow(encoded, 2.2);
                }

                return float4(color, 1.0);
            }
            ENDHLSL
        }
    }
}
