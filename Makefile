.PHONY: outdated update diff diff-all upgrade changes

installed := $(HOME)/.nix-profile
build     := nix build --no-link --print-out-paths .\#default

# Neovim + plugin lines of a closure diff, as "name: old → new" (or "added" / "removed").
plugins := grep -E '^(neovim-unwrapped|vimplugin-|tree-sitter)' | sed 's/^vimplugin-/  /' | grep . || echo "  nothing"

# 1. Which newer versions exist upstream? Read-only: flake.lock is not touched.
outdated:
	@echo "Newer upstream (installed → latest):"
	@$(build) --recreate-lock-file --no-write-lock-file | xargs nix store diff-closures $(installed) | $(plugins)

# 2. Pin those versions: bump every flake input in flake.lock, then show what changed.
update:
	nix flake update
	@$(MAKE) --no-print-directory diff

# What `make upgrade` would install: flake.lock vs the installed profile.
diff:
	@echo "Pinned in flake.lock, not installed yet (installed → pinned):"
	@$(build) | xargs nix store diff-closures $(installed) | $(plugins)

# Same, but every package in the closure.
diff-all:
	@$(build) | xargs nix store diff-closures $(installed)

# 3. Install. The profile follows the flake it was installed from (see `nix profile list`);
#    for a GitHub flake that means the updated flake.lock has to be pushed first.
upgrade:
	nix profile upgrade nvix
	@$(MAKE) --no-print-directory changes

# Plugin changes made by the last upgrade (previous vs current profile generation).
changes:
	@echo "Changed by the last upgrade:"
	@d=$$(dirname $$(readlink $(installed))); \
	cur=$$(readlink $$d/profile | sed -E 's/profile-([0-9]+)-link/\1/'); \
	nix store diff-closures $$d/profile-$$((cur-1))-link $$d/profile-$$cur-link | $(plugins)
