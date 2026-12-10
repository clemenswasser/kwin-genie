# Genie — macOS genie minimize effect for KWin

Native KWin effect plugin reproducing the macOS Tahoe genie minimize/restore animation.

![A Dolphin window minimizing into its task manager icon and restoring](docs/genie-demo.webp)

- **Faithful:** the mesh generator is a bit-exact port of the Dock's genie routine, and rendering
  matches WindowServer's per-cell projective texture mapping.
- **Any panel edge:** the window funnels into its task manager icon on bottom, top, left and right
  panels, across multiple monitors and at fractional scale.
- **Follows Plasma:** 500 ms, scaled by the global animation speed; hold **Shift** for 10× slow
  motion. Windows narrower or shorter than 5 pt use the Dock's scale fallback, as macOS does.

![The genie funnel toward panels on the bottom, top, left and right edge](docs/genie-directions.webp)

## Install

On Fedora, from [COPR](https://copr.fedorainfracloud.org/coprs/clemens/kwin-genie/), rebuilt
automatically for every KWin update:

```sh
sudo dnf copr enable clemens/kwin-genie
sudo dnf install kwin-effect-genie
```

From source, with `kwin-devel` (6.8), `extra-cmake-modules`, Qt 6 and KF6 CoreAddons development
packages:

```sh
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
sudo cmake --install build
```

Then select **Genie** in System Settings → Animations → Window minimize. KWin keeps an already
loaded effect library mapped, so after reinstalling use `tools/reload_effect.sh` or log out and in.

KWin plugins have no stable ABI: a source install must be rebuilt after every KWin update.

## License

GPL-2.0-or-later, see [LICENSE](LICENSE). The mesh and shadow algorithm are a reverse-engineered
reimplementation, see [PROVENANCE.md](PROVENANCE.md). This is a third-party KWin effect and is not
affiliated with or endorsed by Apple.
