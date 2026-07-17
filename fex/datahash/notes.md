# Notes

- Flat single-directory package: `DataHash.m` (the user-facing function), `uTest_DataHash.m` (unit test), and `license.txt`. The only possible path entry is the root, so `paths` is just `.`.
- No `tests` extra_paths group: the unit test `uTest_DataHash.m` lives in the same root directory as the main function, so it is unavoidably on the path already; adding a `tests` group would just duplicate `.`. The test's own header says it "is not needed for processing and can be deleted", but there is no separate folder to segregate it into.
- Version left blank. The source carries only internal revision markers (`$JRev: ... V:043` in `DataHash.m`) and a `HashVersion = 4` field, but the latter is the version of the hash algorithm output, not the package release number. Neither maps cleanly to a numeric package version, so I did not invent one (e.g. "4.3" from V:043 would be a guess).
- License set to `BSD-3-Clause`: `license.txt` is the standard 3-clause BSD text (copyright Jan Simon, 2018-2019), and the file headers also say `$License: BSD`.
- Homepage/repository left blank: the sources reference File Exchange pages of *other* tools (GetMD5, Compute Hash, Serialize/Deserialize) but never state DataHash's own URL, and I was instructed to base fields only on the source directory.
