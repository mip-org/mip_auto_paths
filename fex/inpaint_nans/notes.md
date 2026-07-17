# Notes

- **Default path is `Inpaint_nans`, not `.`** — the repo root contains only `license.txt`; all callable code (`inpaint_nans.m`, `inpaint_nans_bc.m`) lives in `Inpaint_nans/`. The demo images (`monet_adresse.jpg`, `garden50.jpg`) and the polished demo script `inpaint_nans_demo.m` also sit in that folder, so they ride along on the default path. This matters because `test/test_main.m` does `imread('monet_adresse.jpg')` and finds the image via the path.
- **`Inpaint_nans/test` → `tests` group (borderline)** — `test_main.m` is not an assertion-based test suite; it is a figure-producing exercise script (closer to a demo). I kept it in `tests` because the author placed it in a folder named `test` with a `test_main` entry point, but it would not fail loudly on regression.
- **`Inpaint_nans/demo` → `examples` group** — contains only the older demo script `inpaint_nans_demo_old.m` plus published HTML output (`demo/html`); the `html` subfolder is browse-only material and is not listed.
- **`Inpaint_nans/doc` omitted entirely** — `methods_of_inpaint_nans.m` is a prose essay wrapped in a block comment (not callable documentation code) and `Nomination comments.rtf` is non-MATLAB material.
- **Version left blank** — `inpaint_nans.m` says "Release: 2" (2006) while the bundled `validstring` subfunction says 1.0 (2010); there is no unambiguous package-level numeric version in the source, so I did not invent one.
- **License** — `license.txt` is the standard 2-clause BSD text (John D'Errico, 2009), hence SPDX `BSD-2-Clause`.
- **Homepage** — the doc essay cites File Exchange object id 4551 (`.../fileexchange/loadFile.do?objectId=4551`); I recorded the modern canonical form of that same FEX id.
