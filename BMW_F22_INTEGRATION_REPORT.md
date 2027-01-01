# BMW model integration report

## Imported asset
- Asset: BMW F22 "EUROFIGHTER" [FREE]
- Author: autoNgraphic
- Source: https://sketchfab.com/3d-models/bmw-f22-eurofighter-free-d4ffe0df9066481fa028eb1e1348c4b0
- License: Creative Commons Attribution 4.0 (CC BY 4.0).
- Attribution is required. Commercial use is permitted under the asset license, subject to its terms.
- Full attribution text is preserved in `vehicles/bmw/m4_g82/MODEL_LICENSE.txt`.

## Technical inspection
- glTF 2.0 scene with 59 nodes, 57 meshes, 34 materials and 27 textures.
- External binary geometry buffer: approximately 18.1 MB.
- The model archive supplied by the user was approximately 13.1 MB compressed.
- The imported scene references its binary buffer and texture files using relative paths; those files were copied without changing their names or internal paths.

## Integration changes
- Added the model under `vehicles/bmw/m4_g82/model/`.
- Updated the BMW vehicle config and vehicle scene to load `scene.gltf`.
- Hid the old primitive wheel and steering-wheel visuals in the main driving scene to avoid drawing them over the imported model. The existing wheel nodes remain in the scene for the current rig script.
- Updated `vehicles/ASSET_MANIFEST.json`.

## Important naming correction
The supplied model is a BMW F22 "EUROFIGHTER", not a BMW M4 G82. The existing garage/config label remains BMW M4 G82 for now to avoid silently changing the game's existing vehicle ID, pricing, and physics. The visible vehicle model will therefore be an F22 while the current UI label says M4 G82; this mismatch should be corrected in a follow-up pass.

## Validation limits
The archive structure, glTF JSON, mesh/material/texture counts, license text, and all relative asset references were inspected. A Godot editor/import run and Android export were not performed in this environment, so runtime rendering, orientation, scale, and APK compatibility are not yet verified.
