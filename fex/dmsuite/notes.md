# Notes

- The package is a single flat directory of 26 .m files with no subdirectories, no README, no setup/startup script, and no license file. All callable functions live at the root, so `paths` is just `.`.
- `contents.m` lists eight example files (cerfa.m, cerfb.m, matplot.m, ce0.m, sineg.m, sgrhs.m, schrod.m, orrsom.m) under "VII. Examples". They sit in the same root directory as the library functions rather than in an examples folder, so there is no directory to put in an `examples` group; they come along with the root path. Some of them (e.g. cerfa/cerfb, ce0, sgrhs) are also function files used by the example scripts, so shipping them on the default path is harmless.
- No version number appears anywhere in the sources (only "Notes added May 2003" and per-file 1998/2000/2003 modification comments), so `version` is left blank.
- No license text or SPDX-identifiable terms are present — only a no-guarantees disclaimer in contents.m — so `license` is left blank. `homepage`/`repository` are blank because no URL appears in the source files.
- `contents.m` (lowercase) serves as the package's Contents/help index; it is documentation-as-code and lives on the root path naturally.
