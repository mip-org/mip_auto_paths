# auto_paths — trainer for automatic mip.yaml path detection

Detects a package's `paths:` and `extra_paths:` (mip.yaml) from the source
tree alone, trained against the ground truth in `mip-core/packages/` plus a
growing set of File Exchange packages. Current status: **71/75 pass** (see
[Known gaps](#known-gaps) for the 4 accepted exceptions).

- `auto_determine_paths.m` — the detector. `[paths, extraPaths] =
  auto_determine_paths(pkgDir)` returns main paths and extra_paths groups
  (`tests`, `examples`), all relative to `pkgDir`. Recursive yaml entries are
  represented expanded (flat list), matching how mip's
  `mip.build.compute_addpaths` flattens `recursive: true`.
- `harness/` — evaluation harness (runs under numbl, no MATLAB needed):
  - `build_manifest.py` — scans `../mip-core/packages/*/*/source.yaml` and
    `fex/*/source.yaml` into `manifest.json`. Frozen mip release branches
    are skipped (see `SKIP`); `mip@main` reads its ground truth from the
    local `../mip` checkout.
  - `fetch_sources.sh` — fills `cache/<name>@<release>/repo`. Handles git
    (shallow clone at the pinned branch, submodules included), zip,
    tarball, and `fex` sources. Deliberately does NOT apply `remove_dirs`/
    `remove_files` or the channel-file overlay: the detector must work from
    a raw source tree. `normalize_repo` cleans up whatever shape the
    archive came in: a lone top-level wrapper dir (GitHub/FEX zips), a
    `.mltbx` payload (`[Content_Types].xml` + `fsroot/` → use `fsroot/`), a
    lone nested archive (old FEX zips wrapping a `.tar.Z`), and stray
    `__MACOSX` dirs. For File Exchange, `?download=true` is tried first
    (mirroring `mip.install.from_url`); if that 500s (some Add-On-packaged
    entries do), it falls back to scraping the landing page for the
    `mlc-downloads/.../packages/zip` URL.
  - `evaluate_all.m` — expands each mip.yaml through
    `mip.build.compute_addpaths` against the fetched tree, runs the
    detector, and compares as sets. Fairness filters: paths under recipe
    `remove_dirs` are masked from both sides; ground-truth entries that
    don't exist in the raw tree (channel-overlay dirs such as numbl shims)
    are dropped.
  - `shims/` — builtins numbl lacks (`isvarname`, `fileattrib`).
- `run_eval.sh [id ...]` — run the suite (all samples, or a subset like
  `manopt@8.0.0`).
- `agent_prompt.md` — natural-language packaging instructions for an AI
  agent. Deliberately describes general principles, not this script's
  mechanics: on new packages (e.g. from File Exchange), agent-vs-script
  disagreements are the signal for where the script should improve.
- `compare_agents.sh` / `harness/compare_agents.m` — one-off comparison
  tool: given `agent_runs/<name>/{src,mip.yaml}` (an agent's yaml against a
  source copy), diffs it against the detector's own output. Used to sanity
  check the detector against fresh agent runs outside the tracked fex/
  corpus; `agent_runs/` itself is gitignored scratch space.
- `webapp/` — browser version of the same agent-vs-detector comparison:
  drop in a package zip downloaded from the File Exchange, it is extracted
  in the browser, the detector runs on it under numbl (npm package), an
  OpenRouter agent writes a mip.yaml from the same tree via
  `agent_prompt.md`, and the two are diffed. See `webapp/README.md`.
  Deployed to GitHub Pages on push to main.

## Detector strategy (priority order)

1. **Mirror the package's own path-setup script** (`startup*`, `setup*`,
   `install*`, `import*`, `init*`, `*path`): parse `addpath`/`genpath`
   calls — `...` continuations, `cd` tracking, `fullfile`/`[var 'x']`
   forms, genpath-variant helpers with call-site or in-helper excludes,
   `pathsvar = {'a','b'}` cell lists, multi-argument `addpath('a','b')`
   (each literal its own entry, unlike bracket-concatenation which joins
   into one path), and the low-level `path(pathListVar, path)` idiom
   (semicolon-joined path strings built by concatenation, e.g. FSDA's
   `addFSDA2path.m`). Packagers write mip.yaml by reading these scripts, so
   this reproduces their choices (cvx, mmess, manopt, distmesh, meshpart,
   flam, chunkie, surfacefun, sedumi, jigsaw, mesh2d, fsda). Entries this
   tier mirrors are still filtered through the same non-runtime-material
   rules as the heuristic walk (see 4) — an author's script adding a
   doc/build/dev-toolchain dir, or a demo-named dir with zero real MATLAB
   content, doesn't earn it a place on the path or in a group.
2. **Demo-only root**: if the root's only scripts are demos, their addpath
   calls define the path (disk/spherical_conformal_map).
3. **Self-managing package**: ≥2 root library files that addpath their own
   subdirs at runtime → root only (spm).
4. **Heuristic walk** with skip rules: doc/build/dev/lang-binding dir names,
   vendored checkouts (dirs with their own `.git`, `*-master` zip-drops),
   platform-binary dirs, underscore/hidden dirs, mutually-shadowing variant
   siblings (mole grids), dirs addpath'ed only by demo scripts (aabb-tree
   mesh-file), and dirs addpath'ed only by a short, non-setup-script-named
   "loader" file whose whole body is devoted to computing a directory and
   calling addpath on it (delta-sigma-toolbox's `addPIS.m` — an opt-in
   extra a user calls deliberately, distinct from a real setup script,
   which is authoritative and mirrored instead per tier 1).

Cross-tier conventions: top-level test/example dirs route to `extra_paths`
(tests = walked recursively, examples = the top dir only, and only with
MATLAB-facing content — `.m`/`.mlapp`/`.mlx`, and specifically a `function`
declaration rather than a MATLAB-`publish`-style narrative script, so a
folder of docstyle tutorials doesn't count); dirs found by a recursive
setup-script expansion stay on the main path verbatim; root (`.`) is
included when it has runtime code or a `Contents.m` toolbox index; a
`<dir>doc` sibling of an included dir rides on the main path when it's
pure documentation, or routes to `examples` when it also bundles runnable
code (gui-layout-toolbox's `layoutdoc` vs. docmaker's `docmakerdoc`); a
`mex/` dir of C sources without same-basename `.m` wrapper stubs is a build
dir, not a path; a root that's a pure wrapper (no code, one subdir holding
the whole toolbox) has its group scan run inside that subdir too
(inpaint_nans, stltools).

All file reads go through `read_text_file`, which normalizes CRLF line
endings using `char(13)`/`char(10)` — **not** `sprintf('\r')`, which numbl
does not expand to an actual carriage-return byte (unlike `\n`, which it
does handle correctly; this was a real numbl bug, since fixed upstream).
Skipping this normalization silently breaks every line-anchored regex in
the parser on Windows-authored sources (common on File Exchange).

## File Exchange training samples

`fex/<name>/` holds File Exchange packages used as additional training
samples. Checked in: `source.yaml` (the FEX landing URL), the agent-authored
ground-truth `mip.yaml`, and the agent's `notes.md`. NOT checked in: the
downloaded source, which lives only under `cache/<name>@fex/` (gitignored).

To add one:
1. Create `fex/<name>/source.yaml` containing
   `source:\n  fex: "<landing url>"`.
2. `harness/build_manifest.py && harness/fetch_sources.sh`.
3. Have an AI agent author `fex/<name>/mip.yaml` from
   `cache/<name>@fex/repo` using `agent_prompt.md` (the agent must not see
   the detector or any existing mip.yaml, and should be told to base
   decisions only on that directory's contents). Review it; it is the
   ground truth.
4. `./run_eval.sh <name>@fex` (fex samples are part of the full suite too).

When sourcing new candidates (e.g. via a browser-based AI agent browsing
the File Exchange listing), check for duplicates against packages already
covered under a different name or source (e.g. a GitHub-hosted mip-core
package that happens to also have its own FEX listing) before adding.

## Training workflow

The channel convention (established 2026-07): every package with a real
top-level test/example dir exposes it as an `extra_paths` group; demo
content uses the group name `examples`.

To add packages: drop them into mip-core/packages, re-run
`harness/build_manifest.py`, `harness/fetch_sources.sh`, then
`./run_eval.sh`. On mismatch, either generalize the detector (preferred —
no per-package branches) or, if the mip.yaml deviates from the channel
convention without cause, fix the mip.yaml. Before adding a new heuristic,
check it against the *whole* suite, not just the failing case — several
attempts this far (routing every nested test/demo dir under any main-path
directory into a group; treating any bare `doc`/`docs` folder with runnable
content as an examples candidate) fixed the target package but broke
several already-passing ones, and were reverted in favor of narrower,
content-based rules or accepting the case as a known gap.

## Known gaps

Four samples are accepted as documented exceptions rather than chased with
narrower heuristics, since each requires reasoning a lightweight script
can't safely generalize without risking regressions elsewhere:

- **feature-selection-library** (fex): the demo script's `addpath(genpath(
  './lib/drtoolbox'))` pulls in a bundled third-party dimensionality-
  reduction toolbox that the ground truth excludes — correctly — only
  because *nothing in the library's own documented methods calls into it*,
  a whole-codebase usage-analysis judgment. `eval_metrics/` (a real,
  unmentioned top-level dir) is included in the ground truth on human
  judgment alone, not because anything requires it — supplementing
  demo-only-root mirroring with other top-level content dirs would fix
  this but contradicts `disk_conformal_map`/`spherical_conformal_map`
  (same shape, no such supplement in their ground truth). Its
  `examples: "."` group likewise has no analogous passing precedent.
- **fsda** (fex): a `doc/` folder of real `.mlx`/`.ipynb` tutorials, never
  referenced by any setup or demo script. Generalizing "bare `doc` folder
  with runnable content → examples" to catch this broke `spot/doc` and
  `tensor_toolbox/doc`, which mix narrative MATLAB-`publish` scripts with
  small doc-toolchain helper *functions* (not narrative scripts) — a
  distinction between "real example" and "doc-generation support code"
  that requires deeper judgment than a cheap structural check can draw.
- **toolbox-graph** (fex): `toolbox_graph/off`, a pure mesh-data directory
  (no `.m` files at all) that belongs on the path only because the
  package's own demo calls `path(path, 'off/')` (a form the parser doesn't
  handle) and `read_mesh.m` looks up bare mesh names via the MATLAB path at
  runtime — a data-lookup justification, not a code one.
- **topotoolbox** (fex): `DEMdata`/`ttlem/DEMs` (pure-data dirs justified
  only by README prose describing them as example data) and `ttlem/Help`
  (a nested, one-level-deep tutorial dir). A generalization that scanned
  every main-path directory's children for group candidates fixed
  `ttlem/Help` but wrongly exposed nested test/demo dirs in several
  already-passing packages (`finufft/matlab/examples`,
  `chunkie/chunkie/demo`, `fmm3dbie/matlab/{examples,test}`) and was
  reverted.
