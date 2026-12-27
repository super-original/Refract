<p align="center">
  <img alt="" src="program_info/com.superoriginal.Refract_256.png" width="128">
</p>

<h1 align="center">Refract</h1>

<p align="center">
  A Minecraft launcher for macOS with native Liquid Glass, based on <a href="https://github.com/PrismLauncher/PrismLauncher">Prism Launcher</a>.
</p>

<p align="center">
  <img alt="The Refract window: a grid of instances, a glass toolbar, and an inspector for the selected instance" src="docs/images/home.png" width="820">
</p>

Refract manages separate Minecraft installations, each with its own mods, worlds and settings. It keeps Prism Launcher's features and puts them in a window built from real macOS controls.

> [!NOTE]
> Refract is no longer maintained. There won't be updates or fixes, but you're welcome to fork it.
>
> It is a fork itself. It is **not** Prism Launcher, and it isn't affiliated with or endorsed by the [Prism Launcher project](https://prismlauncher.org). Please don't report Refract's problems to them.

## What's different

- **Native Liquid Glass.** The toolbar, buttons, inspector and sidebars are the system's own, so they glow, stretch and adapt as they do in any Mac app.
- **An inspector for the selected instance**, with Play, Kill and everything else you can do with it.
- **The same look everywhere.** Settings, instance windows, New Instance and the dialogs share one theme and icon set.
- **Your choice of theme.** Prism Launcher's themes, icon packs and cats are still in Settings > Appearance.
- **Its own data folder**, `~/Library/Application Support/Refract`. If you already use Prism Launcher, Refract offers to copy your data the first time it opens.

<table>
  <tr>
    <td><img alt="Installing a modpack from Modrinth" src="docs/images/new-modrinth.png"></td>
    <td><img alt="The settings of an instance" src="docs/images/instance-settings.png"></td>
  </tr>
  <tr>
    <td><img alt="The version page of an instance" src="docs/images/instance-version.png"></td>
    <td><img alt="The Appearance settings" src="docs/images/settings-appearance.png"></td>
  </tr>
</table>

## Installing

You need a Mac with Apple silicon and macOS 27.

1. Download the disk image from [Releases](https://github.com/super-original/Refract/releases/latest), open it, and drag Refract to Applications.
2. Open Refract. macOS will block it, because it isn't notarized by Apple.
3. Go to System Settings > Privacy & Security, scroll down, and click **Open Anyway**.

Refract doesn't update itself. The update button opens Prism Launcher's releases, so you can see what's new there.

## Building

You also need Xcode 27 and [Homebrew](https://brew.sh).

```sh
brew install cmake ninja extra-cmake-modules openjdk@17 qtbase qtsvg qtimageformats qtnetworkauth cmark libarchive qrencode tomlplusplus
git submodule update --init libraries/libnbtplusplus
./build-macos.sh
open install/Refract.app
```

The first build takes several minutes. To run the tests, use `ctest --test-dir build`.

The icon is made in Icon Composer. After changing `program_info/Refract.icon`, run `program_info/genicons.sh` (needs `imagemagick`) to update the other icon files.

## If you fork it

- `CMakeLists.txt` still contains Prism Launcher's API keys for Microsoft sign-in, CurseForge and Imgur. Prism Launcher asks forks to use their own keys or remove them. Without them, the features that need them stop working.
- The build script doesn't sign the app with a developer identity, so other Macs will block it until you sign and notarize it.

## Credits and license

The design is based on a [concept by kirdercee](https://x.com/kirdercee/status/2131344235832201339).

Refract is built on the work of the [Prism Launcher](https://github.com/PrismLauncher/PrismLauncher), PolyMC and MultiMC contributors. News, help pages, translations and game metadata come from Prism Launcher's servers.

The code is available under the [GPL-3.0-only](LICENSE) license. The logo and related assets are under [CC BY-SA 4.0](program_info/LICENSE). [COPYING.md](COPYING.md) lists the licenses of everything else, including the Lucide icons.

Refract is not affiliated with Mojang or Microsoft.
