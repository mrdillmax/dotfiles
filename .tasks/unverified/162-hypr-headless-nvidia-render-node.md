# tests/hypr-headless.sh is red on the proprietary-NVIDIA host

`tests/hypr-headless.sh` starts the real Hyprland on `/dev/dri/renderD128`
with `LIBGL_ALWAYS_SOFTWARE=1` and `AQ_DRM_DEVICES` (the ai-box recipe from
the AGENTS.md Sandbox section). On the user's host the only render node
belongs to the proprietary NVIDIA driver (GTX 1060, `nvidia-drm`), and the
software recipe dies there: `CBackend::create() failed!`, so the test FAILs
in 0.4s. Observed 2026-12-17: `./tests/run.sh` baseline was 74 green with
hypr-headless red. The skip path only covers "no render node exists"; a
host whose only node is nvidia-drm has no software-rendering path for the
recipe, so the test can never pass as written.

- [ ] Decide the host behaviour: skip green when the render node is
      nvidia-drm (e.g. read the driver symlink under
      `/sys/class/drm/<card>/device/driver`), or start Hyprland without
      forcing software rendering when a real GPU driver is present -- the
      latter must keep the live session out of reach (private
      `XDG_RUNTIME_DIR`, never the host `WAYLAND_DISPLAY`).
- [ ] Mutation-check the chosen path and record red/green in `notes:`.

Related: 116 built the harness
(`personal/unverified/116-headless-hyprland-smoke-tests.md`); this is a
host-compatibility gap in its environment recipe, not in the assertions.

---
date: 2026-12-17
commit: `67e3976`
files: `tests/hypr-headless.sh`
check: On this host (nvidia-drm as the only render node): ./tests/run.sh hypr-headless skips green with the nvidia reason and the make check test target is green. On a host with an open GPU driver the test must still start the real compositor and never skip.
notes: Fixed 2026-12-17: skip green when the render node driver (sysfs device/driver) is nvidia. Option B (start without LIBGL_ALWAYS_SOFTWARE on nvidia) was probed and rejected: the same CBackend::create() failure with and without the flag while a live session runs on the GTX 1060. Mutation check: a never-true driver condition turns the test red (CBackend fail), restore byte-identical (diff) -> green skip. Related unverified task 163 (renumber of the duplicate 133) is unrelated to this fix.
