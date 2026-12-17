SHELL := /bin/bash

# No built-in rules: `make install` must not copy install.sh into ./install.
MAKEFLAGS += --no-builtin-rules
MAKEFLAGS += --no-builtin-variables

DOTFILES_DIR := $(patsubst %/,%,$(dir $(abspath $(lastword $(MAKEFILE_LIST)))))

.DEFAULT_GOAL := help

.PHONY: help lint test check audit doctor hooks

help:
	@printf '%s\n' \
	  'Developer targets:' \
	  '  make lint     bash -n + shellcheck + text trailing newlines' \
	  '  make test     shell test suite (temporary HOME, live files untouched)' \
	  '  make check    lint + test + audit + doctor' \
	  '  make audit    read-only repository audit' \
	  '  make doctor   read-only system and config health check' \
	  '  make hooks    install the repository pre-commit hook (DRY_RUN=1)' \
	  '' \
	  'User-facing work:' \
	  '  ./install.sh            main menu' \
	  '  ./install.sh --help     usage and options'

# Shell scripts to lint: every tracked *.sh file plus any file whose FIRST
# line is a bash/sh/zsh/ksh/dash shebang (extensionless scripts such as the
# modules' ~/.local/bin tools). First line only and a real shell only, on
# purpose: `git grep -l` would also match shebang-looking lines buried in
# code blocks, and carla.desktop's first line is `#!/usr/bin/env xdg-open`.
# hooks/pre-commit applies the same rule to staged files.
#
# The final-newline pass below covers every text file (the rule
# hooks/pre-commit blocks on and tests/style.sh checks): same enumeration
# (tracked + untracked, git-ignored excluded), grep -qI skips binaries, an
# empty file has no last line.
lint:
	@scripts=$$(git ls-files --cached --others --exclude-standard | while IFS= read -r f; do \
	  case $$f in \
	    *.sh) printf '%s\n' "$$f" ;; \
	    *) head -n1 "$$f" 2>/dev/null | grep -qE '^#!.*\b(bash|sh|zsh|ksh|dash)\b' && printf '%s\n' "$$f" ;; \
	  esac; \
	done); \
	if [ -n "$$scripts" ]; then \
	  printf '%s\n' "$$scripts" | xargs -r -n1 bash -n && shellcheck -x $$scripts; \
	fi
	@bad=$$(git ls-files --cached --others --exclude-standard | \
	while IFS= read -r f; do \
	  grep -qI . "$$f" 2>/dev/null || continue; \
	  if [ -n "$$(tail -c1 "$$f")" ]; then printf '%s\n' "$$f"; fi; \
	done); \
	if [ -n "$$bad" ]; then \
	  printf 'lint: missing trailing newline:\n%s\n' "$$bad" >&2; \
	  exit 1; \
	fi
	@printf 'lint: ok\n'

test:
	./tests/run.sh

audit:
	./scripts/audit.sh

doctor:
	./scripts/doctor.sh

CHECK_TARGETS := lint test audit doctor

check:
	@status=0; \
	summary=(); \
	for target in $(CHECK_TARGETS); do \
	  if $(MAKE) --no-print-directory "$$target"; then \
	    summary+=("  $$target: ok"); \
	  else \
	    summary+=("  $$target: FAILED"); status=1; \
	  fi; \
	done; \
	printf '\n== check summary ==\n'; \
	printf '%s\n' "$${summary[@]}"; \
	if ((status)); then \
	  printf 'check: one or more targets failed\n'; \
	else \
	  printf 'check: all targets passed\n'; \
	fi; \
	exit $$status

hooks:
	@./scripts/install-hooks.sh $(if $(filter 1,$(DRY_RUN)),--dry-run,)
