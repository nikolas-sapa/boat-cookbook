# Ship's Cookbook — Makefile
#
# Every recipe target runs the recipe's own demo script from its folder.
# Costs below are the MEASURED per-run cost from each recipe's README
# (Standard plan, default 4 vCPU / 8 GB machines, per-second billing).
#
#   make help          list targets
#   make list          boat list (non-destructive, shows your sandboxes)
#   make recipe-01     run one recipe (spends its stated cost on your wallet)
#
# NOTE: there is deliberately NO bulk-delete target. Delete sandboxes
# one at a time with `boat delete <ID>` after reading `boat list`.

BOAT := boat

.PHONY: help list clean recipe-01 recipe-02 recipe-03 recipe-04 \
        recipe-05 recipe-06 recipe-07 recipe-08 recipe-09

help:
	@echo "Ship's Cookbook — targets"
	@echo "  make list       show your sandboxes (boat list)"
	@echo "  make clean      reminder: delete sandboxes individually (boat delete <ID>)"
	@echo "  Per-run cost, measured in the recipes (USD):"
	@echo "  recipe-01 first catch, < 0.0001 | recipe-02 crows nest, 0.00053"
	@echo "  recipe-03 preview deck, 0.00045 | recipe-04 convoy, 0.00054"
	@echo "  recipe-05 galley economy, 0.030 per 1,000 runs | recipe-06 dry dock, 0.00083"
	@echo "  recipe-07 long voyage, < 0.001 | recipe-08 night watch, 0.00015"
	@echo "  recipe-09 first mate, 0.00012-0.00026"

list:
	@$(BOAT) list

clean:
	@echo "No bulk delete by design. Review and remove one at a time:"
	@$(BOAT) list
	@echo "Then: boat delete <ID>"

recipe-01:
	cd recipes/01-first-catch && python3 demo.py

recipe-02:
	cd recipes/02-crows-nest && ./shoot.sh

recipe-03:
	cd recipes/03-preview-deck && ./serve.sh

recipe-04:
	cd recipes/04-convoy && ./convoy.sh

recipe-05:
	cd recipes/05-galley-economy && ./galley-economy.sh

recipe-06:
	cd recipes/06-dry-dock && python3 serve.py

recipe-07:
	cd recipes/07-long-voyage && ./long-voyage.sh

recipe-08:
	cd recipes/08-night-watch && ./night-watch.sh

recipe-09:
	cd recipes/09-first-mate && ./first-mate.sh
