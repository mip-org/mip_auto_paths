# Notes

- All runtime code lives in the single `stlTools/` subdirectory; the repo root contains only `license.txt`, so the root (`.`) is not on the path.
- `stlDemo.m` and the sample STL files (`femur_binary.stl`, `sphere_ascii.stl`) sit in the same directory as the library functions, so they cannot be split into an `examples` group without splitting a directory. They ride along on the main path; no `extra_paths` groups are declared.
- The demo loads its samples by bare filename (path lookup), so keeping the data files in the on-path directory is also functionally correct.
- License text is the standard FEX BSD variant with redistribution clauses plus no-endorsement clauses; recorded as BSD-3-Clause.
- No version is stated anywhere in the source (readme/license have no version number), so `version` is left blank. Homepage/repository left blank as well — the readme links other authors' FEX pages but not this package's own page, and web lookup was out of scope.
- Minor upstream inconsistency (no packaging impact): `stlDemo.m` reads `sphere300faces.stl`, but the shipped sample is named `sphere_ascii.stl` (and the readme swaps the ascii/binary descriptions of the two samples).
