<p align="center">
  <img src="site/assets/openmzd-monogram.svg" width="56" height="56" alt="OpenMZD" />
</p>

<h1 align="center">OpenMZD Docs</h1>

<p align="center">
  Open-source Linux platform, infotainment OS, and hardware docs for Gen-1 Mazda Connect.
</p>

<p align="center">
  <a href="https://openmzd.github.io/docs/">Docs</a> ·
  <a href="https://openmzd.github.io/docs/getting-started/">Getting Started</a> ·
  <a href="https://openmzd.github.io/docs/cheatsheet/">mzd-kit Cheat Sheet</a> ·
  <a href="https://openmzd.github.io/docs/bench-setup/">Wire a Mazda bench</a> ·
  <a href="https://github.com/orgs/OpenMZD/discussions">Discussions</a> ·
  <a href="https://discord.gg/kSDvCh2GH">Discord</a>
</p>

## Repositories

- **[`OpenMZD/mzd-kit`](https://github.com/OpenMZD/mzd-kit)**: Linux BSP, zero-brick dual-boot, hardware API, SDK, and desktop simulator.
- **[`OpenMZD/greenlight`](https://github.com/OpenMZD/greenlight)**: Flagship pure-Rust infotainment OS with wireless CarPlay and native audio.
- **[`OpenMZD/cprxd`](https://github.com/OpenMZD/cprxd)**: Standalone, head-unit-agnostic Wireless CarPlay receiver daemon in Rust.
- **[`OpenMZD/aarxd`](https://github.com/OpenMZD/aarxd)**: Architecture RFC and blueprint for a standalone Android Auto receiver daemon.

## Local Check & Preview

```bash
./scripts/check-site.sh
python3 -m http.server 8000 --directory site
```

Licensed under [GNU GPL-3.0-or-later](LICENSE).
