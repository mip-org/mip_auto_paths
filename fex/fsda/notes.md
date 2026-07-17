# Notes on fsda mip.yaml

## Author's setup script as ground truth
The repo ships `addFSDA2path.m`, which is exactly the kind of author-provided
path-setup script the instructions say to trust first. It adds: root,
`multivariate`, `regression`, `clustering`, `graphics`,
`datasets/regression`, `datasets/multivariate`,
`datasets/multivariate_regression`, `datasets/clustering`, `combinatorial`,
`utilities`, `utilities_stat`, `utilities_help`, `examples`, `FSDAdemos`.
I mirrored most of this list but deviated in three places (below), each time
because a later, more specific rule in the instructions (keep non-runtime
material off the path; demos/examples are opt-in) overrides the general
"mirror the author's script" guidance.

## Deviations from addFSDA2path.m

- **`utilities_help` — excluded entirely.** Its `Contents.m` labels every
  function category `UTIHELP`, and the functions themselves
  (`publishFS`, `xmlcreateFS`, `htmlwriteFS`, `CreateFSDAhelpFiles`,
  `publishFunctionAlpha`, `setToolboxStartEnd`, etc.) are the FSDA
  maintainers' own documentation/build toolchain for generating the
  toolbox's HTML help from structured .m comments. I grepped the rest of
  the tree (`regression`, `multivariate`, `clustering`, `graphics`,
  `docsearchFS.m`, `installHelpFiles.m`) for calls into these functions and
  found none — nothing an ordinary user or the package's own runtime code
  needs. This is a textbook "developer utility / build script" per the
  packaging rules, so it stays off the default path even though the
  author's own script adds it.

- **`FSDAdemos` — omitted entirely (not even in `examples`).** The folder
  contains only `demos.xml` (registers an entry in MATLAB's Demos browser)
  and a `html/` subfolder of pre-rendered static HTML write-ups — no `.m`
  files anywhere. Per the instructions, a folder with no MATLAB-related
  content should be omitted rather than added to any path group.

- **`examples` — moved from default path to the `examples` extra_paths
  group.** This folder holds real runnable MATLAB code (GUI demo functions
  like `GUIcorr`, `GUIregress`, brushing GUIs `brushFAN`/`brushRES`/`brushROB`,
  and `quickselectFS_demo`/`quickselectFSw_demo`), so it isn't trivial. But
  the instructions are explicit that demos/examples are opt-in, not part of
  the default path, regardless of what the author's own setup script does.
  I checked whether any core function in `regression`/`multivariate`/
  `clustering`/`graphics`/`utilities` calls into these example functions
  (e.g. whether `cascade.m`/`cabc.m` invoke `brushRES` etc. as part of
  normal plotting) — the only hits were "See also" doc comments, not actual
  calls — so nothing in the default runtime path depends on `examples`
  being loaded.

## Other exclusions (not on addFSDA2path.m's list either, so straightforward)

- **`apps`** — three `.mlappinstall` bundles (packaged MATLAB Apps), not
  path-loadable source.
- **`doc`** — added to the `examples` group rather than excluded, since it
  contains genuine `.mlx` live-script tutorials (`GettingStarted.mlx`,
  `ExamplesPCA.mlx`, etc.) plus their `.ipynb` counterparts — real
  MATLAB-related tutorial content, not trivial, fitting the "tutorials go
  in `examples`" rule.
- **`helpfiles`** — pre-built HTML documentation and `license.txt`; no
  code.
- **`mex`** — a single C source file (`TBrhowei.c`) plus its compiled
  Windows-only binary (`TBrhowei.mexw64`). Grepped the whole tree for calls
  to `TBrhowei` and found none outside the `mex` folder itself, so it's
  unused, platform-specific, non-runtime material — excluded per the "keep
  C/C++ sources off the path" and "alternatives/platform builds" rules.
- **`+aux`, `regression/private`, `multivariate/private`, `clustering/private`,
  `graphics/private`, `graphics/+graphics`, `utilities/private`,
  `utilities/privateFS`, `utilities_stat/private`, `examples/private`** — all
  correctly left off the path list since MATLAB resolves namespace
  (`+name`) and `private` folders through their parent directory.
- **`runAllMyTestsFS.m`** (root-level script) — this is a maintainer tool
  that regenerates `Contents.m` files and runs FSDA's own doc-example
  checks; there's no dedicated `tests/` folder with a real suite anyone
  else can run, so I did not add a `tests` extra_paths group. The script
  remains reachable simply because root (`.`) is on the default path
  (needed anyway for `docsearchFS.m`, `installHelpFiles.m`, and the `+aux`
  namespace), but nothing was added specifically for it.

## Other fields

- **License**: `helpfiles/FSDA/license.txt` states the toolbox is under the
  "European Union Public Licence (EUPL)" but never states which version
  (1.1 vs 1.2), so there's no unambiguous SPDX id to fill in — left blank
  rather than guess.
- **Version**: no version string found anywhere in the tree (no
  `Contents.m` at root, no version field in `info.xml`, no changelog) —
  left blank.
- **Homepage/repository**: `FSDAdemos/demos.xml` lists
  `http://rosa.unipr.it/FSDA.html` as the toolbox's `<website>`, used as
  `homepage`. A maintainer-only build script
  (`utilities_help/private/CreateFSDAtoolboxFile.m`) clones
  `https://github.com/UniprJRC/FSDA.git`, which is the clearest signal of
  the canonical source repository, used as `repository`.
