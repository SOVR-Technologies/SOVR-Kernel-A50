<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="assets/sovr_kernel_dark.png">
    <source media="(prefers-color-scheme: light)" srcset="assets/sovr_kernel_light.png">
    <img alt="SOVR Kernel" src="assets/sovr_kernel_light.png" width="100%">
  </picture>
</p>

<p align="center">
  <a href="https://github.com/openela/kernel-lts"><img src="https://img.shields.io/badge/Linux-4.14.357--openela_+_ELTS-1f2328.svg?logo=linux" alt="Linux Kernel"></a>
  <a href="https://github.com/SOVR-Technologies/SOVR-Kernel-A50/releases/tag/v4.3"><img src="https://img.shields.io/badge/Release-SOVR_v4.3-0969da.svg?logo=github" alt="Release"></a>
  <a href="https://semiconductor.samsung.com"><img src="https://img.shields.io/badge/SoC-Exynos_9610-1f2328.svg" alt="Target SoC"></a>
  <a href="https://github.com/ClangBuiltLinux"><img src="https://img.shields.io/badge/Compiler-Clang_23.1.5_(ThinLTO)-1f2328.svg" alt="Compiler"></a>
  <a href="https://github.com/KernelSU-Next/KernelSU-Next"><img src="https://img.shields.io/badge/Root-KernelSU--Next_v3.4.2-1f2328.svg" alt="Root"></a>
  <a href="https://gitlab.com/simonpunk/susfs4ksu"><img src="https://img.shields.io/badge/Stealth-SuSFS_v1.5.5-1f2328.svg" alt="SuSFS"></a>
  <img src="https://img.shields.io/badge/MM-MGLRU_+_ZSTD_6.6-1f2328.svg" alt="MGLRU and ZSTD">
  <img src="https://img.shields.io/badge/Idle-TEO_+_EMS-1f2328.svg" alt="TEO and EMS">
  <img src="https://img.shields.io/badge/SELinux-Enforcing_(All_Builds)-0969da.svg" alt="SELinux Enforcing">
  <a href="https://github.com/sponsors/ruuiii-tk"><img src="https://img.shields.io/badge/Sponsor-GitHub_Sponsors-ea4aaa.svg?logo=githubsponsors&logoColor=white" alt="GitHub Sponsors"></a>
</p>

---

> [!IMPORTANT]
> ### Release Status & Testing Rings (`v4.3`)
> * **One UI 6+ (Android 14) — Hardware Validated:** Tested on real Galaxy A50 hardware under strict **SELinux Enforcing** with Android 14 VINTF compliance (`0` errors), TEO active on `exynos_idle3`, clean `NetBpfLoad` startup, and zero boot/runtime crashes.
> * **One UI 4 (A12), One UI 3 (A11) & AOSP/GSI (A12+) — Community `-BETA`:** All 8 builds ship **SELinux Enforcing** with per-target AnyKernel3 staging and matched Mali Bifrost DDKs (`R26P0` A11 / `R32P1` A12 / `R38P1` A14).
> * Share feedback or logs (`dmesg` / `last_kmsg` / `logcat`) on [GitHub Issues](https://github.com/SOVR-Technologies/SOVR-Kernel-A50/issues) or [XDA Forums](https://xdaforums.com/t/kernel-a505-4-14-357-sovr-kernel-v4-0-oneui-4-1-6-1-tested-a11-a16-anykernel3-ksu-next.4803872/), or support development via [GitHub Sponsors](https://github.com/sponsors/ruuiii-tk).

---

## Overview

**SOVR Kernel** is a hardened, zero-bloat Linux kernel built for the **Samsung Galaxy A50** (`SM-A505F/FN/G/GN/N`, Exynos 9610). Built on **OpenELA Linux LTS (`4.14.357`)** with rolling **ELTS** security backports through `4.19.325`, **v4.3** is compiled with **Clang 23.1.5** (`LLVM 23` + `ThinLTO` + `LLD` safe ICF + `-O2` Cortex-A73 pipeline tuning) and combines **KernelSU-Next v3.4.2**, **SuSFS v1.5.5**, **MGLRU**, **Linux 6.6 ZSTD**, **TEO cpuidle**, native **EROFS**, and **fq_codel + Google BBR** networking.

---

## Key Features & Changes (`v4.3`)

### 🛡️ Security & Kernel Hardening
* **Defense-in-Depth Mitigation Suite:** Strict **SELinux Enforcing** across all 8 builds, `SW_TTBR0_PAN`, disabled SLAB merging (`SLAB_MERGE_DEFAULT=n`), page allocator freelist randomization (`SHUFFLE_PAGE_ALLOCATOR`), dynamic heap/page zeroing (`init_on_alloc`), register zeroing on return (`ZERO_CALL_USED_REGS`), per-syscall kernel stack randomization (`RANDOMIZE_KSTACK_OFFSET`), `BPF_UNPRIV_DEFAULT_OFF`, expanded ASLR (`24`/`16`), `HARDENED_USERCOPY`, `FORTIFY_SOURCE`, `SCHED_STACK_END_CHECK`, and `DEBUG_LIST`.
* **Upstream Security & Spoofing:** Critical security backports through Linux `4.19.325` plus mainline HID, UVC, and USB audio CVE fixes (`CVE-2024-50302`, `CVE-2024-53104`, `CVE-2024-53197`), hardened VFS defaults, and built-in `/proc/cmdline` bootloader/warranty spoofer.

### 🧠 Memory, Compression & Storage
* **Modern MM Backports:** **Multi-Gen LRU (MGLRU)** with upstream workingset/per-zone reclaim and `zsmalloc` fixes, proactive compaction (`vm.compaction_proactiveness`), `watermark_boost`, and `MADV_COLD` / `MADV_PAGEOUT` / `process_madvise()`.
* **ZRAM & Flash Filesystems:** Upgraded **Linux 6.6 `zstd` (`v1.5.2`+)** with post-6.6 fixes for ZRAM (+ LRU writeback), native **EROFS** with big-pcluster & per-CPU high-priority decompression kthreads, F2FS fixes, Dynamic Fsync 2.0, and **Anxiety** (default) alongside `CFQ`, `FIOPS`, `SIO`, `ZEN`, `Deadline`, `NOOP`, `MQ-Deadline`, and `Kyber`.

### ⚡ CPU, Idle & Toolchain Efficiency
* **TEO CPUIdle + EMS Scheduling:** Backported **TEO** cpuidle governor set as default for `exynos_idle3`, paired with EMS + Energy Adaptive (`CGROUP_TOPAPP` → `PERF`, background → `EFF`), OPP-aligned Exynos 9610 input booster, and `sovr_boot_booster`.
* **LLVM 23.1.5 + Exynos BSP Stability:** Switched to balanced `-O2` + `ThinLTO` with Cortex-A73 tuning, hardware ARMv8 crypto (`AES`, `SHA2`, `CRC32`, `ChaCha20-NEON`), FP/NEON forbidden in LTO codegen, ARM64 `copy_page`/`copy_template` optimizations, and `__iomem` SRAM alignment fixes across Exynos ACPM and CHUB/nanohub.

### 🌐 Networking & Ecosystem Isolation
* **Hardened Low-Latency Stack:** **`fq_codel`** (default, `CAKE` available) + **Google BBR**, TCP **SYN cookies** & **RFC1337** enabled by default with raised TCP auto-tuning max share, WireGuard v1.0.0, and SCSC Wi-Fi NAPI/GRO.
* **Clean Per-Target Packaging:** Strictly isolated AnyKernel3 staging per ROM (pure EROFS on One UI 6+, dedicated `init.sovr.rc` on AOSP), target-matched Mali DDK (`R26P0` / `R32P1` / `R38P1`), Android 14 VINTF compliance, restored USB ADB gadget mode, non-NFC `startup_old.tzar` TZDEV fallback, and synchronized `core`/`default` defconfigs.

---

## Technical Specifications

| Parameter | Specification |
| :--- | :--- |
| **Linux Baseline** | `4.14.357-openela` (LTS) + ELTS Backports (sync `4.19.325`) |
| **Target Device** | Samsung Galaxy A50 (`SM-A505F`, `FN`, `G`, `GN`, `N`) — Exynos 9610 |
| **GPU Driver** | ARM Mali-G72 MP3 (Bifrost `R26P0` A11 / `R32P1` A12 / `R38P1` A14) |
| **Toolchain & Flags** | ClangBuiltLinux `clang 23.1.5` + `lld 23.1.5` + `ThinLTO` (`-O2`, Cortex-A73 tuning) |
| **CPUIdle / Preemption** | **TEO** (`exynos_idle3`) · `CONFIG_PREEMPT=y` |
| **Memory & ZRAM** | **MGLRU** + Proactive Compaction + **Linux 6.6 ZSTD** ZRAM |
| **Root & Stealth** | KernelSU-Next `v3.4.2` (Code `33355`, UAPI v5) + SuSFS `v1.5.5` non-GKI |
| **SELinux & VINTF** | Strict **Enforcing** across all 8 builds · Android 14 FCM compliant (`0` errors) |
| **Networking** | `fq_codel` (default) + Google BBR · SYN cookies + RFC1337 enabled |

---

## Release Matrix (`v4.3` — 8 Enforcing Packages)

Available under [GitHub Releases (`v4.3`)](https://github.com/SOVR-Technologies/SOVR-Kernel-A50/releases/tag/v4.3):

| Ecosystem | Target Android | Root Variant | File Name |
| :--- | :--- | :--- | :--- |
| **One UI 6+** | Android 14 (Fresh 6 / EROFS) | **KernelSU-Next + SuSFS** | `SOVR-Kernel-v4.3.A14_OneUI6_A50_KSU.zip` |
| **One UI 6+** | Android 14 (Fresh 6 / EROFS) | Rootless / Magisk | `SOVR-Kernel-v4.3.A14_OneUI6_A50.zip` |
| **One UI 4** | Android 12 (Fresh 4 / Stock) | **KernelSU-Next + SuSFS** | `SOVR-Kernel-v4.3-BETA.A12_OneUI4_A50_KSU.zip` |
| **One UI 4** | Android 12 (Fresh 4 / Stock) | Rootless / Magisk | `SOVR-Kernel-v4.3-BETA.A12_OneUI4_A50.zip` |
| **AOSP / GSI** | Android 12+ | **KernelSU-Next + SuSFS** | `SOVR-Kernel-v4.3-BETA.A12_AOSP_A50_KSU.zip` |
| **AOSP / GSI** | Android 12+ | Rootless / Magisk | `SOVR-Kernel-v4.3-BETA.A12_AOSP_A50.zip` |
| **One UI 3** | Android 11 (Stock Samsung) | **KernelSU-Next + SuSFS** | `SOVR-Kernel-v4.3-BETA.A11_OneUI3_A50_KSU.zip` |
| **One UI 3** | Android 11 (Stock Samsung) | Rootless / Magisk | `SOVR-Kernel-v4.3-BETA.A11_OneUI3_A50.zip` |

---

## Installation

1. Unlock bootloader and install **TWRP** / **OrangeFox** recovery on your Galaxy A50 (`SM-A505x`).
2. Back up your current `boot` image.
3. Flash the exact ZIP matching your ROM (`OneUI6`, `OneUI4`, `OneUI3`, or `AOSP`) and root choice (`_KSU` vs rootless).
4. Wipe Dalvik / ART Cache *(optional)* and reboot to **System**.
5. For `_KSU` builds, install the **KernelSU-Next Manager APK**.

---

## Building from Source

```bash
git clone https://github.com/SOVR-Technologies/SOVR-Kernel-A50.git
cd SOVR-Kernel-A50

# Toolchain expected at $HOME/toolchains/neutron-clang (Clang 23.1.5 / LLVM 23)
./build.sh -d a50 -a 14 -v oneui -k   # One UI 6+ (A14) KSU
./build.sh -d a50 -a 14 -v oneui      # One UI 6+ (A14) Non-KSU
./build.sh -d a50 -a 12 -v oneui -k   # One UI 4  (A12) KSU
./build.sh -d a50 -a 12 -v oneui      # One UI 4  (A12) Non-KSU
./build.sh -d a50 -a 12 -v aosp -k    # AOSP GSI  (A12+) KSU
./build.sh -d a50 -a 12 -v aosp       # AOSP GSI  (A12+) Non-KSU
./build.sh -d a50 -a 11 -v oneui -k   # One UI 3  (A11) KSU
./build.sh -d a50 -a 11 -v oneui      # One UI 3  (A11) Non-KSU
```

---

## Credits & License

* **Linux Kernel & OpenELA** (`4.14` LTS) · **ClangBuiltLinux / LLVM** · **Samsung OSRC**
* **The Fresh Project** (TenSeventy7 & PeterKnecht93) · **KernelSU** (tiann) & **KernelSU-Next** (rifsxd) · **SuSFS** (simonpunk)
* **Gao Xiang & Linux EROFS** · **osm0sis** (AnyKernel3) · **cat658011, Tim Zimmermann, Lord Boeffla & flar2**

Licensed under the **GNU General Public License v2.0 (GPL-2.0)**. See [COPYING](COPYING).
