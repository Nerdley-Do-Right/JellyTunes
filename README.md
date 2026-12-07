<p align="center">
  <img src="newicon.png" alt="JellyTunes Icon" width="128" height="128" />
</p>

# JellyTunes

A Jellyfin music player for 32-bit iOS.
It's intended to be used as a sideloaded iPA, not a tweak to avoid cluttering up the system partition.

Made this a while back and decided to share it.

You will need theos, because at the time I actualy made this on a PC, so have fun with that. It uses the iOS 6.1 sdk.

To install you can just download the IPA from releases. Code contributions welcome, feedback welcome.

Please avoid completely vibecoded commits.

## Features: 
- Library Browsing
- Playlists
- Direct play and transcodes.
- Offline Downloads
- has a toggle if you hate secuirty to allow untrusted certs, ymmv with it, just use HTTP if you can.
- Themes, yes there is a dark theme, highly reccomend it.

## Building

Requires [Theos](https://theos.dev/) and the `iPhoneOS6.1.sdk` at `$(THEOS)/sdks/iPhoneOS6.1.sdk/iPhoneOS6.1.sdk`.

```bash
# Release IPA
make clean && make package PACKAGE_FORMAT=ipa FINALPACKAGE=1
```

Output lands in `packages/`.
