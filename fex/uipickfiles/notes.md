# Notes

- The package is a single M-file (`uipickfiles.m`) plus `license.txt` at the root, so `paths` is just `.`. There are no docs, tests, examples, or other directories, so `extra_paths` is omitted.
- Version `1.25` comes from the header comment in `uipickfiles.m` ("Version: 1.25, 25 August 2025"). A second version header ("Version: 1.1, 8 November 2014") appears deeper in the file but belongs to the bundled `subdirs` subfunction, not the package.
- License: `license.txt` is the standard 3-clause BSD text (retain notice / reproduce in binary / no endorsement), so SPDX `BSD-3-Clause` — even though the third clause has a blank where the organization name should be.
- `sort_nat` (FEX 10959) is mentioned as needed for natural-order sorting, but the code explicitly checks `which('sort_nat')` and disables that sort mode when absent, so it is an optional enhancement, not a hard dependency. `dependencies` is left empty.
- Homepage/repository left blank: the only URL in the source points to sort_nat's File Exchange page, not to uipickfiles itself, and no other homepage is stated in the source directory.
