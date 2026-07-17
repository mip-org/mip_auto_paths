# Notes

- **Single path entry.** All runtime code lives in `VariablePrecisionIntegers/`: 26 top-level
  functions (nextprime, totient, powermod, etc.) and the `@vpi` class folder. The `@vpi`
  folder is found through its parent, so only the parent is listed. The repo root holds only
  `license.txt`, so `.` is omitted.
- **`html/` off the path.** It contains only the published output of `demo_vpi.m`
  (demo_vpi.html plus PNGs) — documentation, not callable code.
- **No `examples` group.** The only demo is `demo_vpi.m`, which sits inside the main code
  directory rather than a separate folder; it rides along on the default path and there is no
  directory to opt into. No test suite exists, so no `tests` group either.
- **Data files.** `_primeslist_.mat` and `Edigits.mat` live inside `@vpi` and are loaded by
  the class methods / `getprimeslist`; `createPrimesList.m` locates the class dir explicitly
  via the path of `vpi.m`. No additional path entry is needed or allowed for a class folder.
- **Version.** Taken from `demo_vpi.m` header: "Release: 5.0" (3/5/09). Individual files
  carry per-file release numbers; 5.0 is the toolbox-level release stated by the author.
- **License.** `license.txt` is the standard FEX BSD text with two redistribution clauses,
  i.e. SPDX `BSD-2-Clause` (copyright 2015 John D'Errico).
- **Homepage/repository blank.** The source tree contains no URL; per instructions I did not
  consult external sources to recover the File Exchange link.
