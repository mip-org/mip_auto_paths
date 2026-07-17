# Notes

- **Author intent is explicit and singular.** `delsig/DSToolbox.pdf` ("Getting Started") says: "Add the delsig directory to the MATLAB path." So the default path is `delsig` only. The repo root holds just `license.txt` and the `delsig` folder, so `.` is not listed.

- **PosInvSet is left off the path entirely.** `delsig/Contents.m` documents `findPIS` with the caveat "(The PosInvSet sub-directory will need to be added to your PATH)", and the author ships `delsig/addPIS.m`, a runtime helper that adds it on demand (the demo `dsdemo7` calls `addPIS` itself). This originally seemed best exposed as an opt-in extra_paths group, but it fits neither of the channel's two established groups (it's not a test suite, not a demo folder) — after review, decided not to introduce a one-off third group name for it. `addPIS` self-locates the toolbox via `which('dsdemo5')`, so the author's own mechanism still works without any mip-side group. PosInvSet also contains generic-named helpers (`sgn.m`, `leftof.m`, `uvar.m`) that argue against putting it on the default path regardless.

- **`delsig/PosInvSet/qhull` is excluded entirely.** It contains only C sources, a Makefile, and COPYING.txt — the bundled qhull library as MEX build material, not runtime MATLAB code.

- **No examples or tests groups.** Demos (`dsdemo1..8`, `dsexample1/2`, `demoLPandBP`, `demo22mash`) live directly inside `delsig/` alongside the library functions, so there is no separate directory to split out, and there is no test suite.

- **MEX sources in `delsig/`** (`simulateDSM.c`, `simulateMS.c`, `simulateESL.c`, `ai2mif.c`) sit next to their `.m` fallbacks; the `.m` versions work uncompiled, so nothing extra is needed on the path.

- **Metadata.** Version "2020.0" from `delsig/Contents.m`. License is the standard 3-clause BSD text in `license.txt` (copyright 2020 Richard Schreier) → SPDX `BSD-3-Clause`. The only URL in the sources is a generic File Exchange search link in the PDF, not a package page, so homepage/repository are left blank. Readme.m notes required MathWorks toolboxes (Signal Processing, Control; optionally Optimization) — these are not mip-installable dependencies, so `dependencies` stays empty.
