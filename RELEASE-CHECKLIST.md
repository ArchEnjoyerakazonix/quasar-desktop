# Before publishing

This folder is a staging copy, not a completed security or portability audit.

- Review character artwork and remaining media rights. See RESOURCE-PROVENANCE.md for identified font and icon licenses and remaining unknowns. Original project code is licensed under MIT; third-party material retains its own terms.
- Gitleaks checked the staged tree and 151 reachable commits in the local Quasar repository without secret matches. That old history contains personal paths and must not be copied into the release. Scan the actual final repository and its history again before pushing; do not add personal state, messages, account settings, credentials, or private URLs.
- All three applications built on the author’s machine and on a clean Arch VM; launcher tests (3/3) and control-center tests (5/5) passed using isolated test homes. Verify runtime integration on the target machine.
- Installation completed on a fresh Arch VM bootstrapped from ISO, with the full source mounted read-only. First login, installer backup and recovery/undo, and a software-rendered Hyprland session have been tested. The installer builds the included wallpaper tooling; the original wallpaper-loop binary is absent and the replacement does not implement timed slideshows.
- Authentication and locking passed an incorrect/correct password test in a disposable VM. Verify the lock and recovery on the target system using a disposable account before relying on it.
- Test audio, network, display brightness, screenshot, panel UI and pet voice / backends on real hardware. The shell suite passes in an isolated test home, but many tests inspect source or simulate behavior rather than testing a graphical compositor. Existing tests do not establish these work on another installation.
- Include user-generated avatars only after exporting their assets separately, excluding chats and secrets.
