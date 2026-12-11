# Pixel Engine Shader
A URP Forward+/SRP Batcher/DOTS instancing compatible PBR-esque toon shader made for use with [PixelEngine](https://github.com/Dasfaust/PixelEngine), but it can be used in any project!

## Preview
![preview](https://github.com/Dasfaust/UniversalToonPBR/blob/main/Docs/hazmat.gif?raw=true)

## Main Features
* Texture atlasing and flipbook support
* Flexible diffuse, specular, and additional light attenuation quantization
* Parallax mapping support
* Emission support
* Robust per-object outlines; edge and inner colors, lighting support, multiple blending modes, and emission support
* Transparency, billboarding, and foliage support

## Viewport sampling

`PixelEngineSubpixelViewport` samples on the source texture's texel grid with `BilinearPointSampling`. The world viewport crops `_EdgeMargin` texels on each edge and applies `_SubPixelOffset`. The `_ATLASED` variant ignores both properties. `_AtlasSlide` moves the read window across the atlas without moving the texel grid.

## Starfield bake

`PixelEngineStarfieldBake` uses a stepped ionization rim for the yaw strip. The same stepped weight controls the rim's density boost and color tint. Debug view `8` shows that weight before compositing.

The yaw strip uses a wrapped fold field to break up its outer skirt and fade low-density gas while retaining brighter strands. The fold field bends the existing detail samples. Debug view `9` shows the raw fold weight. The nadir image keeps a smooth rim and does not use the fold field.
