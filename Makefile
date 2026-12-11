.PHONY: update diff diff-all upgrade changes

# Bump all flake inputs (nixpkgs + flake=false plugin sources).
update:
	nix flake update

# Show plugin version changes: current flake build vs installed profile.
diff:
	@nix build --no-link --print-out-paths .#default \
	  | xargs nix store diff-closures $(HOME)/.nix-profile \
	  | grep -E 'vimplugin|tree-sitter' || echo "no plugin changes"

# Same, but every package in the closure.
diff-all:
	@nix build --no-link --print-out-paths .#default \
	  | xargs nix store diff-closures $(HOME)/.nix-profile

# Install the current flake build into the profile.
upgrade:
	nix profile upgrade nvix

# Show plugin changes made by the last upgrade (previous vs current profile generation).
changes:
	@d=$$(dirname $$(readlink $(HOME)/.nix-profile)); \
	cur=$$(readlink $$d/profile | sed -E 's/profile-([0-9]+)-link/\1/'); \
	nix store diff-closures $$d/profile-$$((cur-1))-link $$d/profile-$$cur-link \
	  | grep -E 'vimplugin|tree-sitter' || echo "no plugin changes"
