# The Third Dimension: Godot starter project

A VR football game for Meta Quest, built in Godot 4.3+ with OpenXR.

## What is in this build

| Feature | Status |
|---|---|
| OpenXR rig, camera, both hand controllers | Done |
| Boots driven by foot trackers, with legs attached to the hips | Done (needs a foot tracking source, see below) |
| B = calibrate boots to floor and facing direction | Done |
| A = spawn a ball (practice mode only) | Done |
| Heavier ball (0.9 kg) with bounce and friction tuning | Done, tune by feel |
| Vibration on every kick | Done |
| Right thumbstick press = boots / gloves | Done |
| Hold a trigger in gloves near the ball to grab, release to throw | Done |
| Regulation goals (7.32 m x 2.44 m) with a soft-body net | Done (v1: back net only, tune stiffness) |
| 3-line button opens the menu | Done |
| Menu: Create Public, Create Private, Discover, Store, Locker, Friends | Done |
| Public matches: pick map, practice or 5-minute match | Done |
| 5-minute match with a scoreboard | Done |
| Private matches with 6-digit codes | Done, but local only (see below) |
| Discover tab listing open public lobbies with map and format | Done, but local only |
| Store, Locker, Friends | "Coming soon" |
| Three maps (stadium, 2027 outdoor, indoor sports hall) | Placeholder geometry |

### Not done yet, and why

- **Online multiplayer.** Other people cannot join your lobbies yet. Codes and the
  Discover list only work on the device that made them. Real lobbies need a backend
  such as Photon, Meta's multiplayer SDK, or your own server. This is the biggest
  remaining job.
- **Player model.** I can't copy the VRFS model because it belongs to another game.
  Make your own in Blender, or license one, and replace the placeholder.
- **Detailed maps.** The stadium, outdoor and hall are simple placeholder boxes. The
  detailed versions need modelled assets (glTF from Blender) placed into `world`.
- **Realistic boot shape.** The boot is a box. Model a boot and swap it into `boot.gd`.
- **Map thumbnails.** Put PNG screenshots in `ui/thumbs/` named `stadium.png`,
  `outdoor_2027.png` and `sports_hall.png`. The menu uses them automatically.
- **Performance.** The project is set up for Quest (mobile renderer, no shadows,
  foveated rendering), but nothing has been profiled on a headset yet.

## Feet: read this before testing

Meta Quest headsets do not track feet. `game.gd` asks for foot trackers at
`/user/foot/left` and `/user/foot/right`. Your options are:

1. Strap a tracker or controller to each ankle, using a runtime that exposes
   foot trackers through OpenXR (for example, SlimeVR or Vive trackers).
2. Use Meta's body tracking, which estimates legs but does not give real foot positions.

Option 1 is needed for the feel you described. The code does not depend on the source,
so you can change the tracker names in `game.gd` to match whatever you use.

## Building the APK

1. Install **Godot 4.3** or newer (godotengine.org) and open this folder as a project.
2. Install the **Godot OpenXR Vendors** plugin from the Asset Library. Enable its
   **Meta** option in Project Settings > XR > OpenXR > Meta.
3. Install **JDK 17** and the **Android SDK**, then set their paths under
   Editor > Editor Settings > Export > Android.
4. Editor > Manage Export Templates > install the templates for your Godot version.
5. Project > Export > Add > Android. Under the XR settings, set the vendor to Meta and
   turn off hand tracking and passthrough unless you add them. Set a unique package name
   such as `com.yourname.thethirddimension`.
6. Export a debug APK for testing, or a signed release APK for the store.
7. Install on a headset with developer mode on:
   `adb install -r TheThirdDimension.apk`

## Meta Horizon Store checklist

Meta changes its requirements often, so check the current list at developers.meta.com
before submitting. It generally includes:

- Target a currently required Android API level, and a supported OpenXR vendor build.
- Comfort options: snap turn, a comfort vignette, and clear seated or standing play.
- Performance that passes Meta's performance verification on Quest 3 and Quest 3S.
  Hold a steady 72 FPS minimum, with 90 FPS as the target.
- Privacy policy URL, age rating, store listing images, and a support contact.
- No copyrighted or trademarked content in the game, including player models, team
  names or kits, and brand names.

## Controls

| Input | Action |
|---|---|
| B (right) | Calibrate boots |
| A (right) | Spawn a ball in practice |
| Right thumbstick press | Toggle boots / gloves |
| Trigger (gloves) | Hold to grab the ball near your hand, release to throw |
| 3-line button (left) | Open or close the menu |
| Right trigger | Point and click in the menu |
