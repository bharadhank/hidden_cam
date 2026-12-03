# Character animation workflow (Method B)

1. Preserve the supplied character appearance as the design reference.
2. Import the static GLB into a character-rigging tool that explicitly supports importing GLB and exporting rigged GLB. Check licensing and whether the tool accepts this model before spending time.
3. Create a compatible humanoid skeleton and bind the mesh (weight painting / skinning). Check shoulders, elbows, hips, knees, and fingers.
4. Add separate clips: `Idle`, `Wave`, `Nod`, `Point`, `Explain`. Keep gestures small and calm.
5. Export a GLB with the skeleton and embedded animation clips; test it in a GLB viewer before using it in Flutter.
6. Render an MP4 greeting/wave clip with a plain cream background and no text. Use the same character model/materials so video and 3D match.
7. Put the MP4 at `assets/videos/guide_wave.mp4` and list the file in `pubspec.yaml` (the videos folder is already declared).
8. Run `flutter pub get` and test on a real device. Add a 2D/fallback mode for devices that cannot render 3D smoothly.

## Master prompt for consistent animation
Use the uploaded SafeLens character reference as the strict identity/design reference. Preserve the same friendly stylized 3D female guide, face, hairstyle, dark green jacket, cream top, blue jeans, backpack, proportions, materials, and colors in every shot. Calm approachable expression, natural subtle blinking and breathing, small friendly wave, gentle nod, then a clear pointing gesture. Full body visible, stable camera, soft studio lighting, cream background, no added accessories, no outfit changes, no text, no logos, no dramatic movement. Make motion loopable and suitable for a privacy-awareness mobile app. Export a clean video and, separately, a rigged 3D model with animation clips if the tool supports it.
