# Notes on topotoolbox mip.yaml

## Author intent
`readme.md` tells users to run `addpath(genpath('...TopoToolbox-2'))`, i.e. put
essentially the whole tree on the path (genpath skips `@class`/`private`
folders automatically, and the author separately warns to `rmpath` any
`.git` folder that genpath might pick up). I treated that as "everything
that is actual runnable code belongs on the path," then pulled out
documentation, generated HTML, and pure example/data folders per the
packaging rules.

## Version / license
`Contents.m` states `Version 2.4 14-June-2022`, matching `readme.md`'s
version history section, so I used `2.4`. `gpl.txt` contains the full GPLv3
text, so I set `license: "GPL-3.0"`.

## Class folders
`@DIVIDEobj`, `@FLOWobj`, `@GRIDobj`, `@PPS`, `@STREAMobj`, `@SWATHobj` (at
root) and `@multiFLOWobj` (under `ttlem/hylands`) are MATLAB class folders.
Per the path-mechanics rule these are never listed directly — MATLAB finds
them through their parent directory, which is already on the path (root, and
`ttlem/hylands` respectively). Their `private` subfolders are likewise never
listed.

## ttlem/hylands and ttlem/LateralDisplacement
These are not demos — they hold functions the main entry points actually
call: `ttlem/HYLANDS.m` calls `updateDrainDir_hylands` (defined in
`ttlem/hylands`), and `ttlem/ttlem.m` calls `lateralDisplacement` (defined in
`ttlem/LateralDisplacement`). Both were therefore added to the default
`paths`, not treated as optional. `ttlem/hylands` also contains precompiled
per-platform MEX binaries (`flowacc_mex.mexa64/.mexmaci64/.mexw64`) sitting
alongside their `.c` source in the same folder — this is normal MATLAB
practice (MATLAB auto-selects the right platform binary), not the
"alternative directories" case the instructions warn about, so the folder is
included as-is; the `.c` source and `.mexw64` binaries themselves are just
files MATLAB ignores/uses appropriately, not something mip needs to curate.

## EGM96
`EGM96/egm96heights.m` is a real callable function, shipped together with
its data file `WW15MGH.GRD` in the same folder (the function needs the data
file to be locatable next to it). Included in the default path.

## Examples group
- `help` (root): contains the three TopoToolbox "usersguide" tutorials as
  runnable `.m`/`.mlx` scripts plus `.doc`/`.pdf` copies — classic
  demo/tutorial material, not needed for normal library use, so it went to
  `extra_paths.examples` rather than the default path.
- `ttlem/Help`: same pattern for the three TTLEM/HyLands tutorials
  (`TTLEM_usersguide_*.m`), so treated the same way. Its `results` sub-folder
  is just an empty output-placeholder (`info` text file saying "results will
  be stored here") and was not listed at all — no MATLAB content.
- `DEMdata` and `ttlem/DEMs`: both hold only data files (`.mat`/`.tif`/`.txt`,
  no `.m` code) that the package's own `readme.md`/`DEMdata/readme.md`
  describe explicitly as "example DEMs that we use throughout in examples and
  user guides." Treated as example data, not core runtime material.

## Excluded entirely
- `html/` — fully generated/published HTML documentation (build output), no
  source value.
- `ttlem/results/` — empty placeholder output directory (just an `info`
  text file), not real content.
- `.asv` files scattered around (`@PPS/intensity.asv`,
  `IOtools/readopenalti.asv`, etc.) are MATLAB editor autosave artifacts, not
  real source; ignored (they don't affect any path decision since they sit in
  folders already classified above).
- Root-level `compilemexfiles.m` is a build script but lives in the same
  directory as genuinely callable code (`Contents.m`, `flowpathapp.m`,
  `mappingapp.m`, `showmethods.m`), and mip.yaml paths are per-directory, not
  per-file, so it inevitably comes along with `.`; no dedicated build-tool
  path was added for it.

## No test suite found
No dedicated test folder or harness exists in this repository (a
`demo_modifystreamnet` function is mentioned in the changelog for an old
version but is not present in this checkout), so no `tests` group was added.
