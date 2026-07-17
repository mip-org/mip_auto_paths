# Notes on feature-selection-library mip.yaml

## Author's own setup script
`Demo.m` (the package's demo/entry script) sets up the path itself:

```matlab
addpath('./lib');            % dependencies
addpath('./methods');        % FS methods
addpath(genpath('./lib/drtoolbox'));
```

This was the starting point, but I deviated from it for `lib/drtoolbox` (see below).

## Included in default paths
- **`lib`** — shared dependencies used throughout `methods/*.m` (e.g. `constructW.m`,
  `EuDist2.m`, `litekmeans.m`, `NormalizeFea.m`, `mutualinfo.m`, `hungarian.m`, etc.).
  Required for normal use of nearly every feature-selection method.
- **`methods`** — the actual feature-selection algorithms (`ILFS`, `infFS`, `ECFS`,
  `mRMR`, `reliefF`, `mutInfFS`, `fsvFS`, `LaplacianScore`, `MCFS_p`, `UDFS`, `cfs`,
  `llcfs`, `FSASL`, `DGUFS`, `UFSwithOL`, etc.) — the documented, user-facing API of
  the library.
- **`eval_metrics`** — `kuncheva_stability.m` and `roc_performancs.m`, small utility
  functions for evaluating feature-selection results (stability index, ROC/AUC).
  Nothing else in the repo calls them, but they are genuine user-facing MATLAB
  functions that are part of the library's own purpose, not tests/build/demo
  material, so I included them by default.

## `lib/@algorithm`, `@data`, `@distance`, `@kernel`, `@loss`, `@svm`, `@fisher`,
`@l0`, `@rfe`
These class folders are a bundled copy of "The Spider" machine-learning toolbox
(Tübingen), used internally by `lib/spider_wrapper.m`, which three of the
documented methods (`rfe`, `L0`, `fisher`, selected via `Demo.m`) depend on. They
are not listed individually — per MATLAB path rules, `@class` folders are resolved
through their parent directory, and that parent is `lib`, which is already on the
path. There is no way to separate them from `lib` since they live directly inside
it rather than in their own subfolder, so unlike `drtoolbox` they could not be
cleanly excluded as a "bundled separate library" without also breaking `rfe`/`L0`/
`fisher`.

## `lib/drtoolbox` — excluded (borderline call)
`Demo.m` does `addpath(genpath('./lib/drtoolbox'))`, so the author's own script
puts it on the path. However:
- It is a bundled, distinctly separate third-party project: the "Matlab Toolbox
  for Dimensionality Reduction" by Laurens van der Maaten (own header/license,
  own non-commercial redistribution terms, own website in the file headers).
  It lives in its own clean subdirectory (`lib/drtoolbox`), unlike the Spider
  classes above.
  bundled library rule ("if the repository bundles a copy of some other library,
  leave it off").
- I grepped all of `methods/*.m` and `lib/*.m`/`lib/@*/*.m` for any reference to
  `drtoolbox`, `compute_mapping`, `intrinsic_dim`, `out_of_sample`, or any of the
  DR technique names (`isomap`, `lle`, `tsne`, `pca`) — there were zero hits.
  None of the 19 documented feature-selection methods actually use it.
- Its own `gui/` subfolder is an interactive dimensionality-reduction GUI
  (`drtool.m`, `choose_method.m`, `.fig` files) unrelated to feature selection.

Given it is unused by the library's own documented functionality and is a clean,
separable bundled copy of another toolbox, I left it (and its `techniques`/`gui`
subfolders) off the path entirely, following the "bundled copy of another
library" guidance rather than the author's demo script.

## `lib/files` — excluded
Contains a single file, `EuDist2.m`, which is an older/alternate version of
`lib/EuDist2.m` (diffed the two — same function, older comments/formatting).
Treated as a redundant alternate copy; left off the path per the
"alternatives -> pick none" guidance. `lib` already provides the current
`EuDist2.m`.

## `lib/compiletools` — excluded
Only contains `.cpp`/`.h` helper sources (`mexarg.cpp`, `mexarg.h`,
`howtouse_mexarg.cpp`) used by `make.m` to build MEX files. Non-runtime C++
build material.

## Root-level `.cpp`/`.h`/`.c` files under `lib` and `lib/drtoolbox/techniques`
(`svm.cpp`, `estmutualinfo.cpp`, `estpab.cpp`, `libsvm_classifier_spider.cpp`,
`computegr.c`, `find_nn.c`, `dijkstra.cpp`, `mexCCACollectData*.c`, etc.) are
MEX source files with no precompiled `.mex*` binaries shipped in the repo.
These don't affect directory selection (they sit alongside `.m` files in
directories already decided on other grounds), but they are non-runtime
source and some methods may not work until the user runs `make.m` to compile
them — out of scope for path selection.

## `make.m` — excluded from default/examples-adjacent concerns
Build/compile script (invokes `mex` on the `.cpp` files). Not part of the
default path. It does end up "reachable" if a user runs `mip load ... --with
examples` since that group points at the package root (`.`, where `make.m`
also lives), but it is inert unless explicitly run and isn't itself flagged as
an example — this was judged an acceptable minor side effect rather than a
reason to omit the demos.

## `extra_paths.examples: "."`
`Demo.m` and `Demo_InfFS.m` are demo/tutorial scripts (their own headers say
"DEMO FILE" / "Demo file for the Feature Selection Library") but they live
loose in the package root rather than in a dedicated `examples/` folder.
Since there's no separate examples folder to point at, I put `.` under the
`examples` extra_paths group so users can opt in and run the demos, per the
"top folder is enough" guidance applied to the root itself.

## No `tests` group
No test suite exists anywhere in the repository (no `test`/`tests` folder;
the only "test"-named file is `lib/@loss/c45tmp.test`, a UCI C4.5 dataset file
used by a loss-function example, not a test suite).

## License
No LICENSE file is shipped. `Demo.m` embeds a full BSD-3-Clause-style license
block ("Redistribution and use in source and binary forms... Neither the name
of the University of Verona... THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT
HOLDERS..."), so I identified it as `BSD-3-Clause`. Note this applies to the
FSLib code itself; the bundled/excluded `drtoolbox` subtree carries its own
separate (non-commercial-use) license, which is a further reason to keep it
off the path rather than distribute it under the FSLib license.

## Version
Taken from the header comment in `Demo.m` ("Version 6.2 October 2018"), which
is newer than the version string in `make.m` ("Version 6.0 March 2018").

## Homepage
No canonical project URL is stated for the library as a whole; the only
project link found in-repo is `http://giorgioroffo.uk` (listed as
"ProjectPage" in `methods/ILFS.m`'s header), attributable to the author,
Giorgio Roffo. Used that as `homepage`; left `repository` blank since no
source-control URL appears anywhere in the source tree.

(Note: a `source.yaml` already exists alongside this package pointing at the
MATLAB Central File Exchange listing; I did not use its contents for any
field here, per the instruction to base every decision only on the contents
of the source directory itself.)
