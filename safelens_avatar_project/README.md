# SafeLens Character Avatar — Flutter Starter

This is a runnable starter structure for the SafeLens **video + interactive 3D hybrid** avatar UI.

## Important status note
The supplied `character_turnaround.glb` is included as the starting model. Its inspected glTF structure has a mesh but **no skeleton/skin and no animation clips**, so it is a static model, not yet a rigged animated avatar. The starter app cannot manufacture rigging automatically. The 3D view is interactive (rotate/view) but the character itself will not wave or walk until you replace this file with a rigged/animated GLB. The video widget expects an MP4 that you create and place at `assets/videos/guide_wave.mp4`.

The scan screen is a UI demo only; it does not detect hidden cameras.

## Run
1. Install Flutter SDK and Android Studio / VS Code.
2. Extract this project folder.
3. Run `flutter pub get`.
4. Run `flutter run` on an emulator or connected device.

## Replace/add assets
- Keep the supplied reference model at `assets/models/character_turnaround.glb`.
- For animated 3D, rig the model in a compatible character-rigging/animation workflow, then export a GLB with a skeleton and animation clips. Replace the GLB while keeping the same path.
- Export a loopable greeting/wave MP4 and save it as `assets/videos/guide_wave.mp4` to use `GuideAvatar(mode: AvatarMode.video)`.
- If an MP4 is not yet available, use `AvatarMode.interactive3D` or `AvatarMode.fallback`.

## Main files
- `lib/main.dart` — app theme and entry point
- `lib/widgets/guide_avatar.dart` — hybrid avatar (video / interactive GLB / fallback)
- `lib/widgets/scan_shield.dart` — animated shield and scanning rings
- `lib/screens/home_screen.dart` — SafeLens home
- `lib/screens/scan_screen.dart` — guided-check demo screen

## Palette
- Cream `#F7F3E8`
- Sage `#A8C3A0`
- Teal `#4F8F89`
- Forest `#23483F`
- Amber `#D6A84F`
- Muted coral `#C9786B`

## Privacy-first wording
Prefer “Possible indicator”, “Needs a closer look”, and “Nothing suspicious was identified during this check”. Avoid claiming that the app can prove a hidden camera is present or absent.
