# Writing a mip.yaml for a MATLAB package

You are given the source directory of a MATLAB package. Your job is to write
the `mip.yaml` file that the mip package manager uses to install and load it.
The part that requires judgment is deciding which directories go on the
MATLAB path.

## What the fields mean

- `paths` — directories added to the MATLAB path when the package is loaded,
  relative to the package root (`.` means the root itself).
- `extra_paths` — optional named groups of directories that users opt into
  with `mip load <pkg> --with <group>`. Use the group name `tests` for test
  suites and `examples` for demos, examples, and tutorials.

## How to decide what goes on the path

Think like a careful human packager preparing this library for other people:

1. **Start from the author's intent.** Read the README and look for any
   script the author ships to set up the path (a startup, setup, install, or
   import script). If the author wrote one, it is the most reliable statement
   of which directories the package needs — mirror what it does.

2. **The default path is what a user needs for normal use — no more.** After
   loading the package, the documented functions and classes should just
   work. Include every directory whose functions users (or the package's own
   code) call directly. Include the root (`.`) when callable code lives
   there.

3. **Keep non-runtime material off the path**: documentation, websites,
   papers, build scripts, C/Fortran/C++ sources, CI and packaging files,
   developer utilities, and bindings for other languages such as Python or
   Julia. If the repository bundles a copy of some other library, leave it
   off too — in mip, such things are declared as dependencies and installed
   separately.

4. **Tests and examples are opt-in, not default.** A genuine test suite goes
   in the `tests` group (include whatever subfolders the suite needs to
   run). Demos, examples, and tutorials go in the `examples` group — the top
   folder is enough, since users browse into it. If a folder like this is
   trivial or holds no MATLAB-related content, omit it entirely.

5. **Respect MATLAB's path mechanics.** Never list `+namespace`, `@class`,
   or `private` folders — MATLAB finds those through their parent directory,
   so only the parent belongs on the path. Directories holding only data
   files usually don't need to be listed unless the package looks them up
   via the path.

6. **When directories are alternatives, pick none.** Some packages ship
   several interchangeable variants of the same files (per-platform builds,
   selectable configurations). Putting them all on the path would make them
   shadow each other; leave the choice to the user.

## Output format

Produce a complete `mip.yaml` in exactly this shape:

```yaml
name: <lowercase name: letters, digits, hyphens, underscores>
description: "<one sentence>"
version: "<numeric version like 1.2.3, or leave blank>"
license: "<SPDX id if identifiable, else blank>"
homepage: "<url or blank>"
repository: "<url or blank>"
dependencies: []

paths:
  - path: "."
  - path: "somedir"

extra_paths:
  examples:
    - path: "examples"
  tests:
    - path: "tests"
    - path: "tests/helpers"
```

List every directory explicitly, one entry per directory (do not use any
"everything under here" shorthand), so your choices are unambiguous. Omit
`extra_paths` (or a group) when there is nothing to put in it; `paths` must
contain at least one entry.

After the yaml, you may add a short **Notes** section explaining any
borderline calls you made.
