# module.conf is the module contract; OPTIONAL marks visibility, never an install gate

Every module ships `modules/<name>/module.conf`, sourced by the installer for
`DESCRIPTION`, `PACKAGES`, `SERVICES`, `REQUIRES` and `SYMLINKS`. `REQUIRES`
resolves into `MODULES` before install so dependencies install together, and a
selected module's `PACKAGES` join the package stage automatically, so the
config stage works without a second package pick. `OPTIONAL=1` marks a feature
the control center can switch off; it never excludes the module from
installation — every module the host supports installs.

## Evidence

- `install.sh`, `load_module_conf`: the sourced keys.
- `lib/install.sh`, `resolve_module_requirements` and `add_module_packages`
  ("A selected module carries its own package requirements").
- `modules/AGENTS.md`, "module.conf": `OPTIONAL` never excludes a module from
  installation.
- Examples: `modules/idle/module.conf` (`REQUIRES=(hypr)`),
  `modules/matugen/module.conf`.
- git: `ea87b53` "Restructure AGENTS.md: split task and module docs, add
  agent skills setup" (module rules as documented; the contract predates the
  split).
