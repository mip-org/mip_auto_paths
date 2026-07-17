# Notes

- **Single-directory package.** Everything the function needs is in the root:
  `crameri.m` (the one public function), `CrameriColourMaps7.0.mat` (loaded by
  name via `load('CrameriColourMaps7.0.mat', ...)`, so it must be on the path),
  and `crameri7.0.png` (read via `imread` by path lookup when `crameri` is
  called with no arguments). So `paths` is just `.`.
- **`html/` left off the path.** It contains only the published output of the
  documentation script (an .html file and PNG screenshots) — non-runtime
  documentation, not needed by any code.
- **No `extra_paths`.** `crameri_documentation.m` is a demo/documentation
  script, but it lives in the root and therefore comes along with the default
  path anyway (`crameri.m` even points users to it via `showdemo
  crameri_documentation`). There is no separate examples or tests directory to
  group.
- **Version left blank.** The bundled data assets are versioned 7.0 and the
  README cites "Scientific colour maps (7.0.1)", but that is the version of
  Crameri's colormap data, not a declared version of this MATLAB wrapper
  package itself; no package version is stated anywhere in the source, so I
  did not invent one.
- **License left blank.** No LICENSE file and no license statement anywhere in
  the source directory.
- **Homepage** taken from the FEX badge link at the top of the README; no
  repository URL appears anywhere in the source, so `repository` is blank.
