# Nix Config

This repo contains the nix config for my macbooks and linux machines.

## Nix-on-Droid hosts

`phone` and `tv` are `kind = "droid"` hosts. They share `hosts/phone/overlay.nix`, which explains the Termux:API setup (the apps must share a signing key and user ID, so the stock F-Droid builds don't work).

- **Apps:** install the CI builds of [nix-on-droid-app](https://github.com/ava-silver/nix-on-droid-app) and [termux-api](https://github.com/ava-silver/termux-api), open Termux:API once, then run `just switch`.
- **Host selection:** `phone` is the default. The `tv` host exports `NIX_DROID_HOST=tv`, so `just` picks it after the first switch. For the first switch, run `NIX_DROID_HOST=tv just switch`.
- **Google TV Streamer:** it has a 64-bit kernel but a 32-bit-only userspace. Use the `master` build of [ava-silver/nix-on-droid-app](https://github.com/ava-silver/nix-on-droid-app) (32-bit app, aarch64 bootstrap). Stock builds don't install.
- **adb on the TV itself:** turn on Developer options > Wireless debugging, then run `tv-adb pair <pairing-port> <code>` and `tv-adb connect <port>`. `tv-adb connect` pins adbd to port 5555, so later `tv-adb connect` calls need no port until the TV reboots.
