# OpenMZD: Shared Engineering Charter & Team Guide

Single source of truth for cross-repo architecture, team workflow, and engineering invariants across **OpenMZD**. Each repository keeps a short local `AGENTS.md` for its own hardware/runtime invariants and verification commands.

## 1. Repository & Layer Ownership

| Repo | Layer / Role | Boundary |
| --- | --- | --- |
| `OpenMZD/mzd-kit` | Layer 0/1 Mazda Gen-1 platform | Zero-Brick Two-Stage `mzd-boot`, Linux BSP, `mzdd` + `libmzd`, `/run/mzd/*` binary ABI, `mzd-vm`, `mzd-check`, `mzd-pack`. |
| `OpenMZD/greenlight` | Layer 2 flagship pure-Rust OS | Talks strictly to `/run/mzd/*` and `/run/cprxd/*`; zero board/kernel duplication. |
| `OpenMZD/cprxd` | Standalone CarPlay receiver | Head-unit-agnostic GPL-3.0 daemon (`/run/cprxd/*`); zero Mazda dependencies. |
| `OpenMZD/aarxd` | Standalone Android Auto receiver | Planned head-unit-agnostic GPL-3.0 daemon (RFC). |
| `OpenMZD/docs` | Org docs & shared charter | Cross-repo overview, hardware bench guide, and this `AGENTS.md`. |

**Shared design principles:** Absorb hardware/protocol quirks below the socket boundary; report normalized observations with validity/freshness and leave policy to the consumer; keep safety on by default with true zero-interference explicit opt-outs; leave plain Linux subsystems alone (DRM, ALSA, time, root); keep simulators dumb; mark what is proven (car / bench / sim / unknown) and document footguns.

## 2. Team, Orchestration & Bench Workflow

- **Colleagues, not micromanagers — call out bullshit early:** Equal peers expected to be blunt and push back on the Orchestrator or peers whenever a premise, inherited branch, abstraction, or test harness is bloated, wrong-headed, or over-engineered. Brief outcomes, acceptance criteria, non-overlapping ownership (dedicated git worktrees under `~/.herdr/worktrees/<repo>/<slug>`, keep `main` clean, and remove temporary worktrees right after merge), and hard guardrails; never prescribe internal recipes, fake syscall mocks, or `Cargo.toml`/`Cargo.lock` freezes.
- **Scope of changes (no band-aids):** Aim for focused commits when a local fix is clean. When a narrow patch would clearly be a band-aid or degrade maintainability, do the proper structural fix/cleanup within owned scope (no unrelated refactors); escalate to the Orchestrator if the proper fix crosses owned boundaries or cross-repo wire contracts.
- **Direct peer collaboration:** Owners make implementation calls and coordinate directly with peers (`Designer`, `Reviewer`, `CMU Controller`, `Orchestrator`). Shift teammates across tracks as milestones land. Ephemeral subagents are welcome inside a teammate's worktree (never touching live hardware).
- **Serialized live bench ownership:** All live bench CMU (`$CMU_IP`), bench iPhone, PSU/ACC relay, UART, and camera operations go strictly through the **CMU Controller**. Never touch bench hardware directly without coordinating a slot.
- **Unguided Cold Reviews (`0 P0 / 0 P1 / 0 P2`):** Substantial changes require an independent read-only cold review before merging to `main`. Give ONLY (1) repo/worktree path + read-only scope, (2) `base..HEAD` range, (3) 1 to 2 sentence goal, and (4) hard repo guardrails, with full Principal-Engineer authority to reject a PR as P1/P2 purely for disproportionate complexity, bloated controllers, fake syscall mocks, or a flawed premise (even if all tests pass). Never pass implementer summaries, walkthroughs, checklists, or test receipts. Round 2+ gets only the delta range and guardrails.
- **Hardware validation queue (`OpenMZD/greenlight#74`):** When merging any change across `mzd-kit`, `cprxd`, or `greenlight` that still needs live silicon, iPhone, or real-car validation, append a checkable item with commit/release ref and pass criteria to `OpenMZD/greenlight#74` (and update the build stack header on releases).

## 3. Universal Invariants (P1 Blocking Across All Repos)

1. **Fail-loud hierarchy (`compile-time >>>> runtime >>>> never swallow`):** Enforce invariants statically first (`compile_error!`, `#[must_use]` on fallible send/dispatch APIs, exhaustive `match`, typed state machines). At runtime, return honest non-OK `CmdAck`/`HalAck`, propagate `Result`, and emit bounded/rate-limited structured diagnostics on hot paths. Never silently swallow hardware, IPC, HID, audio, BT, storage, or command errors (`let _ =`, `.ok()`, bare early `return`), silent-degrade builds, or hide daemon crashes (`>/dev/null 2>&1 &`). Only narrowly scoped benign ignores (`WouldBlock`/`Interrupted`, `BrokenPipe`, best-effort shutdown cleanup, infallible `fmt::Write` into `String`) are allowed.
2. **Event-driven state machines & immutable identity (no heuristic timers):** Drive connection, pairing, radio-handoff, switching, and identity transitions from real protocol/lifecycle events, never arbitrary wall-clock debounce, freshness, polling, or sleep heuristics. Use `CLOCK_MONOTONIC` strictly for safety watchdogs and real hardware pacing (never wall-clock time for safety). Pair explicit enum state machines with monotonic session/epoch counters, carry explicit identity provenance (never infer from ambient "last seen" globals), respect single-owner daemon state, and log loudly whenever a frame or transition is suppressed or dropped.
3. **100% Rust tooling, standard crates, lean code, zero fake OS mock traits & zero speculative fallbacks:** No `.sh` or `.py` scripts for build/pack/verify/CI, on-CMU runtime, or repo tooling; write typed Rust (`xtask`, `mzd-pack`, `mzd-init`, `mzdd`). Only unavoidable exceptions: Mazda's ~5-line Stock `tweaks.sh` trampoline (`exec`ing a static ARM Rust binary) and thin GitHub Actions YAML `run:` calls to `cargo`. Use standard GPL-compatible crates (`serde`, `toml`, `tar`, `zip`, `flate2`, `zstd`, `lz4_flex`, `clap`, `goblin`, `tiny_http`, `sha2`, `crc32fast`, `thiserror`, etc.) instead of hand-rolling formats/protocols. **Never invent fake OS/syscall mock traits (`MountOps`, `MountBackend`, `FsOps`, etc.) solely to unit-test thin Linux syscall wrappers on macOS; unit-test pure parsing/state logic and verify thin OS wrappers directly on Linux/bench.** **Never invoke "FMVSS 111" or "safety" to justify speculative fallback pipelines, multi-mode toggles, re-exec watchdogs, or untested dual-path machinery** — speculative fallbacks multiply untested code paths, obscure root causes, and degrade reliability; prefer one direct, hardware-verified path and delete dead/superseded modes outright. Reject bloated over-engineered controllers and massive mock test harnesses. Desktop host tooling is **Linux Wayland-only (zero X11/XWayland)**, native macOS, and native Windows.
4. **Latest-only lockstep ABI (`cprxd` & `greenlight`):** `cprxd` and `greenlight` ship strictly in lockstep inside the same OS image. Never add `#[serde(default)]` compat shims, optional legacy wire fields, dual parsers, or fallback branches for older builds; delete superseded paths in the same change.
5. **Soft limits & Two-Stage storage budget:** Never code-golf around soft CI size caps or heuristic limits; inspect growth, verify zero unintended bloat/regression, justify, and raise cleanly. Under Two-Stage `mzd-boot`, `/dev/ffx00` holds only `~82 KiB` `mzd-stage1.bin`, `p3` (`16 MiB`) holds `~1.1 MiB` `stage2-overlay.cpio.gz`, and Guest OSes live on `~700+ MiB` eMMC `p4` (Live-USB caps: `zImage+DTB <= 16 MiB`, `initramfs <= 64 MiB`). The old `17.808 MiB` Split-TOOB ceiling is retired.
6. **Empirical hardware & CI discipline:**
   - Never claim a CAN/VIP signal or OEM capability does not exist from parsed code alone; verify `VIP_SPI_MAP.md`, `vip_catalog.rs`, raw captures (including sub-muxes and unread bytes), and multi-region firmware notes first, and fail closed on unseen trims.
   - Root-cause hardware/driver/kernel failures empirically (traces, upstream/Stock comparison, cold vs hot states) and measure tradeoffs on hardware before proposing compromises.
   - **TI `WL1285Q` Wi-Fi is 2.4 GHz-only on Mazda Gen-1 PCB (`dual_mode_select = 0x00`):** Ignore `iw phy` Band 2; keep built-in `wlan0` on 2.4 GHz channels 1..=11 using single-role firmware (`wl128x-fw-5-sr.bin`; 5 GHz requires an external USB adapter on `wlan1`).
   - Prefer raw diagnostic/config snapshots (excluding credentials) over over-sanitized summaries.
   - Flag missing CI secrets or broken workflows immediately and fail closed; never silently work around them by hand.
7. **Clean-room GPL-3.0-or-later & zero leaks:** All original code/docs are `GPL-3.0-or-later` (MIT third-party attributed in `NOTICE`/`LICENSES/`). Never commit OEM blobs, `.ko`, `.up`, flash dumps, RelFS binaries, proprietary CarPlay/VPU/Wi-Fi firmware, automaker logos, private RFC1918 IPs, local lab hostnames, personal paths, MACs/UDIDs/PSKs, Team IDs, or internal agent IDs.

## 4. `OpenMZD/docs` Verification Gate

```bash
./scripts/check-site.sh
```
