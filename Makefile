.PHONY: outdated update diff diff-all upgrade changes

installed := $(HOME)/.nix-profile
build     := nix build --no-link --print-out-paths .\#default

# Neovim + plugin lines of a closure diff, as "name: old → new" (or "added" / "removed").
plugins := grep -E '^(neovim-unwrapped|vimplugin-|tree-sitter)' | sed 's/^vimplugin-/  /' | grep . || echo "  nothing"

outdated:
	@echo "Newer upstream (installed → latest):"
	@$(build) --recreate-lock-file --no-write-lock-file | xargs nix store diff-closures $(installed) | $(plugins)

update:
	nix flake update
	@$(MAKE) --no-print-directory diff

diff:
	@echo "Pinned in flake.lock, not installed yet (installed → pinned):"
	@$(build) | xargs nix store diff-closures $(installed) | $(plugins)

# Same, but every package in the closure.
diff-all:
	@$(build) | xargs nix store diff-closures $(installed)

upgrade:
	nix profile upgrade nvix
	@$(MAKE) --no-print-directory changes

changes:
	@echo "Changed by the last upgrade:"
	@d=$$(dirname $$(readlink $(installed))); \
	cur=$$(readlink $$d/profile | sed -E 's/profile-([0-9]+)-link/\1/'); \
	nix store diff-closures $$d/profile-$$((cur-1))-link $$d/profile-$$cur-link | $(plugins)
