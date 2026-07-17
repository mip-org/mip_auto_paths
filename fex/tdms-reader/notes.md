# Notes

- **Author intent is explicit.** `v2p6/readMe.txt` states: "This folder and the
  'tdmsSubfunctions' subfolder need to be in the Matlab path." The `paths` list
  mirrors that exactly: `v2p6` and `v2p6/tdmsSubfunctions`.
- **Root not included.** The package root contains only `license.txt` and the
  `v2p6` folder — no callable code — so `.` is omitted.
- **`v2p6/private` omitted** per MATLAB path mechanics (found through its parent).
  It holds only documentation-style `.m` files (version history, TODO list, file
  format notes, example calls) anyway.
- **No extra_paths.** There is no test suite and no examples directory. The only
  "examples" content is `private/TDMS_exampleFunctionCalls.m`, which is a
  comment-only documentation file inside `private` and cannot be pathed
  independently.
- **Version** taken from `private/TDMS_VERSION_INFO.m` ("Current Version: 2.6",
  dated 11/11/2020, matching the 2020 copyright in `license.txt`).
- **License** is the standard BSD 3-clause text (Jim Hokanson, 2020) → SPDX
  `BSD-3-Clause`.
- **Homepage/repository left blank.** The source tree contains no URL for the
  project itself (it is a File Exchange download), and per the ground rules I
  did not consult anything outside the source directory.
