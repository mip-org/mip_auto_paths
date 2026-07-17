# Notes for toolbox-graph mip.yaml

## Package layout
The package root contains only `license.txt` and a single subdirectory
`toolbox_graph/`, which holds all the actual code, data, and docs. There is
no code directly at the package root, so `.` is not on the path.

## Default paths

- `toolbox_graph` — the main code directory; almost every function
  (`read_mesh`, `compute_curvature`, `compute_mesh_laplacian`,
  `plot_mesh`, etc.) lives here.
- `toolbox_graph/toolbox` — small shared utility functions
  (`getoptions`, `clamp`, `progressbar`, `isomap`, `rescale`, ...).
  Grepping confirmed these are called directly from many core files
  (`getoptions` is used in 13 files, `progressbar` in 8, `isomap` in
  `compute_parameterization.m`), so this is a required runtime
  dependency, not optional material.
- `toolbox_graph/off` — sample `.off` mesh files (venus, elephant,
  nefertiti, etc.). This is a borderline call: the folder holds only
  data, no `.m` code. I included it in the default path because:
  - `read_mesh.m` resolves a bare mesh name (no extension) by
    searching `exist([file '.' ext])==2` against the MATLAB path —
    i.e. the toolbox's own primary loading function is designed to
    find mesh files through the path.
  - The package's own top-level demo/tutorial script (`content.m`,
    which is exactly what gets published into `html/content.html`,
    the FileExchange-style landing doc) begins with the author's own
    path setup: `path(path, 'toolbox/'); path(path, 'off/');`. Per
    the packaging instructions, an author-provided setup sequence is
    the most reliable signal of what the package needs, so I mirrored
    it.
  - The bundled test suite also calls `read_mesh` with bare names
    (e.g. `test_curvature.m`, `test_wave_equation.m`,
    `test_filling_holes.m`), so tests would not run without `off/` on
    the path either.
  An equally defensible alternative would have been to treat `off/`
  as pure demo/test data and leave it off the default path (forcing
  users to pass full paths to their own mesh files), but that would
  break the toolbox's own documented usage pattern and its test
  suite, so I kept it in `paths`.

## Excluded from paths

- `toolbox_graph/mex` — C++ source (`dijkstra.cpp`,
  `perform_dijkstra_propagation.cpp`, `fibheap.h`, a Visual Studio
  `.sln`/`.vcproj`, and a `fheap/` subfolder of more C++ sources) plus
  `compile_mex.m`, a build script. Excluded as non-runtime/source
  material.
- Precompiled binaries sitting directly in `toolbox_graph/`
  (`perform_dijkstra_fast.dll`, `perform_dijkstra_fast.mexmaci`,
  `perform_dijkstra_propagation.dll`, `.mexglx`, `.mexmaci`) and
  bundled executables (`mesh.exe`, `metro.exe`, `triangle.exe`) don't
  need separate path entries — they're plain files (not folders) that
  ride along inside `toolbox_graph`, which is already on the path.
- `toolbox_graph/html` — published documentation output (HTML +
  PNG screenshots of the demo) and stylesheet/XSL support files.
  Pure documentation, kept off the path.
- Stray editor backup files (`*.m~`) and `.DS_Store` — ignored, not
  real content.
- `toolbox_graph/mex/fheap` — more bundled C++ source, excluded along
  with the rest of `mex/`.

## Tests

- `toolbox_graph/tests` — a genuine suite of ~29 `test_*.m` scripts
  covering curvature, Laplacians, parameterization, Dijkstra,
  simplification, etc. Put in `extra_paths.tests`. Its own `.svn`
  metadata folder is not real content and was ignored.

## Examples

- No dedicated examples/demos folder exists. `content.m` (the
  tutorial/demo script) sits directly inside `toolbox_graph/`
  alongside the library code rather than in its own subfolder, so
  there's nothing separate to add under `extra_paths.examples` — it's
  already reachable once `toolbox_graph` is on the default path.

## Metadata

- **License**: `license.txt` is the classic 2-clause ("Simplified")
  BSD license text (Copyright Gabriel Peyre, 2009) with no
  advertising/endorsement clause, so `BSD-2-Clause`.
- **Version**: no version string found anywhere in the source; left
  blank.
- **Homepage**: `toolbox_graph.m`'s demo comments reference
  `http://www.mathworks.com/matlabcentral/fileexchange/loadFile.do?objectId=5355&objectType=FILE`,
  i.e. FileExchange item 5355. I normalized this to
  `https://www.mathworks.com/matlabcentral/fileexchange/5355`.
- **Repository**: no VCS URL found in the source; left blank.
