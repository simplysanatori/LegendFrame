# HD textures on the Steam Frame

LegendFrame does not need any texture pack. This page is for players who want the
[AI-Enhanced HD texture pack](https://www.nexusmods.com/tombraiderlegend/mods/97) in VR.

The pack was saved without mipmaps, which are the smaller copies of each texture that the game
uses at a distance. Without them, far surfaces shimmer, and in VR that is much worse.
`extras/drm_mipgen` (from upstream 1.2.0) rebuilds the mipmaps and can also cap the texture size.
It writes converted copies and never changes the pack's own files.

Not yet tested on the Frame: no one has run the game with a texture pack there.

## 1. Convert the pack on a PC

Convert on a desktop PC: it is much faster there, and the work needs about the pack's size in free
disk space. `build-linux.sh` should also build it on the Frame's arm64 if g++ is installed there
(untested).

- **Linux:** `extras/drm_mipgen/fix-hd-texture-pack.sh "<unpacked pack folder>"`. It builds
  `drm_mipgen` with `build-linux.sh` (g++) the first time it runs. It then asks for the size and
  writes the result to `<pack folder> - mipmapped`. To run it without questions:
  `fix-hd-texture-pack.sh --max 2048 --no-move --yes "<pack folder>"`.
- **Windows:** drag the pack folder onto `extras/drm_mipgen/Fix HD texture pack.bat`. This needs
  `drm_mipgen.exe`, built with `build.bat`; upstream's release zip ships it.

Choose the **2048 cap** (`--max 2048`). TRL is a 32-bit program, so it runs out of address space
with full 4K textures. On the Frame it also shares memory with FEX and the VR compositor. If the
game still runs out of memory or stutters while loading, convert again with `--max 1024`.

If the conversion is stopped, run it again with the same folder: finished files are skipped.

## 2. The mods folder needs TR7-Menu-Hook

The game reads loose `.drm` files from `<game folder>/mods` only when TR7-Menu-Hook is installed.
TR7-Menu-Hook is an `.asi` plugin, and its ASI loader is a DLL in the game folder.

As of 2026-12-01, the copy of the Frame's game folder on the desktop had no `.asi` file and no `mods` folder, so this is not
installed yet.

On the Frame, Proton must load the ASI loader's DLL from the game folder rather than its own:

- **Add the loader to the shortcut's override.** In the LegendFrame shortcut's launch options, add
  the loader's DLL name next to `d3d9`, for example `WINEDLLOVERRIDES="d3d9=n,b;dinput8=n,b"`. Use the
  name of the DLL that the loader really installs: `dinput8`, `winmm`, `version`, and so on.
- **Running `frame/install.sh` again rewrites the launch options** to `d3d9=n,b` alone. Add the
  loader back after each run.
- **The override can live in the prefix instead.** You can set it under `DllOverrides` in the game's
  prefix (`compatdata/7000`, with winecfg or protontricks). It then survives an installer run.

LegendFrame's installer and uninstaller only touch the files in their manifest
(`.legendframe-files.txt`). They never add, change or remove `mods/` or `.asi` files.

## 3. Copy the converted files to the Frame

Put the converted `.drm` files into the `mods` folder of the Frame's game folder (create it if it
is missing). The game folder is usually:

    ~/.local/share/Steam/steamapps/common/Tomb Raider Legend/

From a Linux PC over SSH, for example:

    ssh <frame> 'mkdir -p "$HOME/.local/share/Steam/steamapps/common/Tomb Raider Legend/mods"'
    scp "<pack folder> - mipmapped"/*.drm \
        <frame>:'.local/share/Steam/steamapps/common/Tomb\ Raider\ Legend/mods/'

Or copy them with a USB drive and the desktop-mode file manager.

To go back to the pack as it was, or to the game's own textures, remove or replace the files in
`mods`.

## Files in extras/drm_mipgen

| File | Use |
|---|---|
| `drm_mipgen.cpp` | the converter (one source for Windows and Linux) |
| `build-linux.sh` / `build.bat` | build it on Linux (g++) / Windows (64-bit MSVC) |
| `fix-hd-texture-pack.sh` / `Fix HD texture pack.bat` | the step-by-step scripts |
| `origtex.txt` | which textures had mipmaps in the original game, and how many |
| `make_ref.py` | rebuilds `origtex.txt` from the game's bigfiles (`python3 make_ref.py <game folder> origtex.txt`) |
| `README.txt` | upstream's player notes for the Windows release |

Run `drm_mipgen` with no arguments to see its options.
