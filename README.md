<p align="center">
  <img src="site/assets/openmzd-monogram.svg" width="64" height="64" alt="OpenMZD" />
</p>

<h1 align="center">OpenMZD Docs</h1>

<p align="center">
  <strong>Organization architecture overview and Gen-1 Mazda Connect hardware bench documentation.</strong>
</p>

<p align="center">
  <a href="https://openmzd.github.io/docs/"><strong>Live Site</strong></a> ·
  <a href="https://openmzd.github.io/docs/bench-setup/"><strong>Bench CMU Setup Guide</strong></a> ·
  <a href="https://github.com/orgs/OpenMZD/discussions"><strong>Discussions</strong></a>
</p>

---

## Repository Family

| Repository | Role |
| --- | --- |
| **[`OpenMZD/mzd-kit`](https://github.com/OpenMZD/mzd-kit)** | Gen-1 Mazda Connect hardware platform: mainline Linux BSP, dual-boot `mzd-boot`, `mzdd` hardware daemon, C/Rust SDK, and `mzd-vm` simulator ([platform docs](https://openmzd.github.io/mzd-kit/)) |
| **[`OpenMZD/greenlight`](https://github.com/OpenMZD/greenlight)** | Flagship pure-Rust infotainment OS built as a Layer-2 guest on `mzd-kit` ([project site](https://openmzd.github.io/greenlight/)) |
| **[`OpenMZD/cprxd`](https://github.com/OpenMZD/cprxd)** | Standalone, head-unit-agnostic Wireless CarPlay receiver daemon in pure Rust |
| **[`OpenMZD/aarxd`](https://github.com/OpenMZD/aarxd)** | Architecture RFC and clean-room blueprint for a standalone Android Auto receiver daemon |

## Guides in This Repository

- **[Architecture Overview](site/index.html)**: High-level map of the OpenMZD stack and repository boundaries.
- **[Bench CMU Setup Guide](site/bench-setup/index.html)**: Complete wiring reference for a silent 2014–2016 Mazda3 Gen-1 development bench (OEM part examples, wire-entry connector pin maps, fused 12 V / ACC relay rails, 3.3 V UART hookup, and first boot).

## Local Validation & Preview

```bash
./scripts/check-site.sh
python3 -m http.server 8000 --directory site
```

## License

Licensed under the **GNU General Public License v3.0 or later** ([`LICENSE`](LICENSE)).
