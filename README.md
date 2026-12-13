# CraftingPotential

WoW Forever add-on for comparing crafting costs, auction sale profit, and expected disenchant profit.

## Install

Build or download `CraftingPotential.zip` and follow the [player guide](CraftingPotential/README.md).

## Develop

From the checkout root, run the offline checks and packager with Python 3.12.

```text
python -m pip install --target .tools -r tests/requirements.txt
python tests/test_addon.py
python tests/test_profit.py
python tests/test_package.py
python tools/package.py
```

With a sibling AuctionPriceLite checkout, `tests/test_addon.py` drives the real provider through a mocked auction scan and verifies that its stock-aware pricing reaches the profit model. The build creates a stable ZIP, a versioned ZIP, and checksums in `dist/`. Pass a release tag matching the TOC version to validate a tagged build. See [Forever client validation](docs/CLIENT_VALIDATION.md) for live smoke-test coverage.
