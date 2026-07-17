# Notes

- The package is a single-function library: `heatmap.m` sits at the root, so `paths` is just `.`. There is no setup/startup script and no README; the function's help header is the only documentation.
- `heatmap_examples.m` (demo script) and `heatmapData.mat` (the data it loads via `load heatmapData`) also live at the root. They cannot be separated into an `examples` extra_paths group without restructuring the package, so they ride along on the default path. Since the root must be on the path anyway, no `extra_paths` group is declared.
- `html/` contains only the published HTML/PNG output of the examples script (documentation), so it is kept off the path.
- License: the bundled `license.txt` is the BSD-style MATLAB File Exchange license, but its third clause ("licensed to you solely for use in conjunction with MathWorks products") makes it a non-standard BSD variant with no exact SPDX identifier, so the `license` field is left blank rather than mislabeled as `BSD-2-Clause`.
- Version and URLs: no version number, homepage, or repository URL appears anywhere in the source directory (the code carries only "Copyright The MathWorks, Inc. 2009-2014" / "Copyright (c) 2016, Ameya Deoras"), so those fields are left blank.
