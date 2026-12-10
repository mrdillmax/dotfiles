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
	  '  make lint     bash -n + shellcheck + md trailing newlines' \
	  '  make test     shell test suite (temporary HOME, live files untouched)' \
	  '  make check    lint + test + audit + doctor' \
	  '  make audit    read-only repository audit' \
	  '  make doctor   read-only system and config health check' \
	  '  make hooks    install the repository pre-commit hook (DRY_RUN=1)' \
	  '' \
	  'User-facing work:' \
	  '  ./install.sh            main menu' \
	  '  ./install.sh --help     every flag for automation'

lint:
	@git ls-files --cached --others --exclude-standard '*.sh' | xargs -r -n1 bash -n
	@bash -n hooks/pre-commit
	@files=$$(git ls-files --cached --others --exclude-standard '*.sh'; printf '%s\n' hooks/pre-commit); \
	shellcheck -x $$files
	@bad=$$(git ls-files --cached --others --exclude-standard '*.md' | \
	while IFS= read -r f; do \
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
