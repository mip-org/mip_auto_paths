# Notes

- The package is a single function file, `grabit.m`, at the repository root (plus `license.txt`). The only path needed is `.`; there are no subdirectories, so no `extra_paths` groups.
- Version: taken as `2.3` from the VERSIONS changelog in the `grabit.m` help text ("v2.3 - fixed bug to work with grayscale image (Jan, 2007)" is the latest entry).
- License: `license.txt` is the MathWorks File Exchange BSD-style license, which adds a non-standard clause restricting use "solely for use in conjunction with MathWorks products and service offerings." That clause means it is not a standard SPDX license (not plain BSD-2-Clause/BSD-3-Clause), so the license field is left blank.
- Homepage/repository: nothing in the source directory identifies a URL, so both are left blank per the instruction to base decisions only on the directory contents.
- The sample image mentioned in the help (`grabit('-sample')`) is embedded in the function as hex data, not shipped as a separate file, so no data directories are involved.
