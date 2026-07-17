# Notes

- Flat package: the two runtime functions (`natsortfiles.m`, `natsort.m`) live at the
  repo root, so `.` is the only path entry. `natsort.m` is bundled by the author and is
  called by `natsortfiles`, so it stays on the default path rather than being treated as
  a vendored external library.
- `html/` holds only the published output of the user guide (HTML + PNGs) — documentation,
  not runtime code — so it is off the path.
- `natsortfiles_UserGuide.m` is demo/tutorial material, but it sits at the root alongside
  the functions, so it is unavoidably reachable once `.` is on the path; there is no
  separate examples directory, hence no `examples` extra_paths group. (The guide references
  a `natsortfiles_test` folder that is not shipped in this download.)
- No test suite is present, so no `tests` group.
- Version: left blank. The sources carry copyright dates (2012–2025) and a release-history
  table but no numeric package version anywhere in the directory.
- License: `license.txt` is the standard BSD 3-clause text (with the organization name left
  blank in clause 3), so SPDX `BSD-3-Clause`.
- Homepage: taken from the user guide's own reference to its File Exchange entry
  (FEX 47434); no repository URL appears in the sources, so `repository` is blank.
