# Host and GPU profiles are two orthogonal profiles over one universal base

The installer keeps one universal base configuration and adjusts it along two
independent axes: the **Host profile** (`desktop`/`laptop`, from battery and
chassis detection, `HOST_NAME` override) layers `hosts/<host>/` files and
gates catalog `host=` rows; the **GPU profile** (six values from virt/lspci
detection) selects the render stack, gates `gpu=` rows and boot files. Unknown
names abort the installer, so a wrong name can never silently install the
wrong machine's files.

## Evidence

- `docs/concepts.md`, "GPU profiles" and "Host profiles": detection, the six
  profiles, and catalog gating.
- `lib/monitors.sh`, `detect_host_type` and `detect_gpu_profile`.
- `install.sh`: the `die "unknown host profile"` and
  `die "unknown GPU profile"` guards.
- `packages/catalog.tsv` header: `host:` and `gpu:` column semantics.
- git: `8f1bf99` "docs: add a concepts page for GPU, hosts, updates, backup".
