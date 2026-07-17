# Notes

- **Flat layout, root only.** All callable code (`spider_plot.m`, `spider_plot_R2019b.m`, `spider_plot_class.m`) lives in the repo root, so `paths` is just `.`. No setup/startup script ships with the package.
- **Three implementations are not shadowing alternatives.** The README describes them as three variants of the same functionality, but each has a distinct function/class name, so they coexist on one path without conflict; all three are intentionally available.
- **`screenshot/` omitted.** It contains only PNG images referenced by the README — documentation material, not runtime content.
- **No `examples` extra_paths group.** The example files (`*_examples.mlx`) sit in the root rather than a subdirectory, so they are already reachable via the default path; there is no separate directory to put in an opt-in group. No test suite exists, so no `tests` group either.
- **Version left blank.** No numeric version appears anywhere in the source (the README changelog is date-based only, latest entry 2026-04-19).
- **License = BSD-2-Clause.** `LICENSE.txt` is the standard 2-clause BSD text (Copyright 2020-2023, Moses).
- **Homepage/repository** taken from the README badges: the File Exchange page (59561-spider_plot) as homepage and the NewGuy012/spider_plot GitHub repo as repository.
