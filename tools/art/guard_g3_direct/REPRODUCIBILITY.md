# Verified authoring replay

One strict end-to-end Linux replay from a fresh work directory passed, with
`--comparison-witness --verify-bytes` enabled. Blender used its strict Python
failure exit option; the coat exporter checked four map entries on the actual
live GLB material (albedo, roughness, normals, occlusion).

Tools: Blender 4.3.2, BoneDry 0.2.0, host Python 3.12.16 and NumPy 2.3.5.
Both final GLBs exactly matched the reviewed candidate bytes:

| Target | Bytes | SHA-256 |
|---|---:|---|
| `zhuchka-rigged.glb` | 1,941,488 | `2885d5c0aa1dd0bcf280f9d0a86860dac88a82535b06dcc233b3d9fabc7a9c25` |
| `zhuchka-rigged-low.glb` | 976,636 | `f11c9a4118240cab76e437231f9761b0a9217d891a7225fb1ca7519fefb52246` |

A deliberately bad input hash was rejected without creating the requested
work directory, and an existing destination was rejected without overwrite.
Blender's missing optional Draco codec falls back to uncompressed glTF; that
was the environment in which these bytes were verified. The observed match
does not extend to different Blender/OS builds or math/texture libraries.
Runtime files were not edited by this replay. The accepted face was not an
input to the authoring executable and was not part of this source delivery.
