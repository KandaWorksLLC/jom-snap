# Jom Snap!

A living-room party game for iPhone. The camera watches up to 4 players, shapes appear on screen,
and every round ends in a snapshot that scores where each body is.

**Version 1.6.1** includes:

- **Onboarding**: step into frame, get a colored ring, a sharp face portrait is taken from a full-resolution still,
  raise both hands to lock in (or the match starts 10 s after the first player is ready).
- **Dodge & Grab**: moving box buddies (jellies, fruit, presents, robots, monsters) to avoid, and from round 3
  golden stars to touch with any body part. 10 stages with up to 3 stars each, saved on the phone.
- **Statue Tag**: dance while the light is green, freeze on red. No knock-outs.
- **Funny Faces**: copy the silly face on screen (big O, sleepy, wink, tilt, look aside) before the snap.
  Judged with face landmarks. Best in tabletop mode.
- **Tabletop and TV modes switch on their own**: no AirPlay means tabletop (the game is on the phone, players sit
  close, so buddies are bigger, slower and stay at head height). Start AirPlay and it becomes TV mode (full body).
- **Gesture menus**: raise a hand to point, hold still to pick (tap fallback on the phone).
- **AirPlay TV screen**: the TV gets its own full-screen game; the phone goes dark (tap for host controls).
- Snapshot replays, gallery with multi-select delete, Save to Photos and Share.
- Camera: back / ultra wide / front, mirror toggle, manual rotation for foldables.

## Building

GitHub Actions (`.github/workflows/build-ipa.yml`) generates the Xcode project with XcodeGen and
builds the `.ipa` when started by hand (Actions → Build IPA → Run workflow) and attaches it to a new GitHub Release for the
current version (see Releases). Releases are never overwritten: bump `MARKETING_VERSION` in `project.yml` before each release build.
Each release includes `SHA256SUMS.txt` so downloads can be verified.

## Sideloading

The IPA is ad-hoc signed; a sideloading tool re-signs it with your Apple ID:

- **Sideloadly** (Mac/Windows): plug in the iPhone, drag the IPA in, sign in with your Apple ID, Start.
- **AltStore / SideStore**: open the IPA from Files with AltStore, or use My Apps → +.

Then on the iPhone: Settings → General → VPN & Device Management → trust your Apple ID, and turn on
Developer Mode (Settings → Privacy & Security) if asked. Free Apple IDs need re-signing every 7 days.
