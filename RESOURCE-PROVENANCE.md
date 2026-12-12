# Resource provenance review

This inventory records evidence, not a legal clearance. Review the remaining
unknowns before publishing.

## Identified resources

- `apps/control-center/src/app/assets/fonts/`: Syne, Unbounded, Plus Jakarta
  Sans and Outfit declare SIL Open Font License 1.1 in their own metadata.
  Their notices and license texts are in `fonts/licenses/`.
- `apps/control-center/src/app/icons/`: 2,050 icons now carry the
  `lucide-static v1.39.0` notice. Its ISC license and the Feather MIT notice
  are included in `icons/licenses/lucide-static-1.39.0-LICENSE.txt`.
- Seventeen UI alias icons have matching geometry with the bundled Lucide
  icons: shortcuts/command, storage/hard-drive, notifications/bell,
  input/keyboard, advanced/sliders-horizontal, apps/layout-grid,
  system/monitor, switcher/copy, sound/volume-2, colors/sparkles,
  about/info, display/monitor, personalization/palette, motion/activity,
  devices/bluetooth, accounts/user and desktop/app-window.
- `device-desktop.svg`, `device-gamepad.svg` and `window-maximize.svg` retain
  Tabler-style source metadata and resemble Tabler icons. Their exact source
  version is not established. The upstream Tabler MIT license is included in
  `icons/licenses/tabler-icons-LICENSE.txt`.
- `third_party/mpvpaper/`: bundled upstream source, version details and
  GPL-3.0 license are included in that directory.
- `apps/quasar/`: an MIT license is present in that application's directory;
  its existence alone does not establish the origin or license of all media.

## Still requires the owner's confirmation

- The character artwork and generated sprite sheets in
  `config/quickshell/chibi-pet/assets/` and `data/default-avatars/` include
  recognizable third-party characters. The latter contains Fang Yuan, Marin
  and Makima. Image generation or possession of references does not establish
  permission to distribute the character designs or source artwork.
- `apps/quasar/assets/screenshots/` contains a GIF and an MP4 preview; verify
  the origin and rights of depicted material. The MP4 has a video stream and
  no audio stream according to ffprobe.
- The owner says the control-center and session-dialog were created for this
  project rather than taken from another repository. The root MIT license now
  covers original project code; third-party material retains its own licenses.
- Other custom SVGs, images and embedded resources outside the identified
  groups need individual review; absence of metadata is not proof of ownership.

Upstream references: [Lucide](https://github.com/lucide-icons/lucide),
[Tabler Icons](https://github.com/tabler/tabler-icons),
[SIL Open Font License](https://openfontlicense.org/).
