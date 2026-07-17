# Notes — gui-layout-toolbox

- **Default path is `layout` only.** All runtime code lives there: `layoutRoot.m`,
  `Contents.m`, and the `+uix` / `+uiextras` namespace folders. The namespace folders
  are found through their parent, so only `layout` is listed. The repo root holds
  just `license.txt` and the two folders, so `.` is not needed.
- **`layout/resources` not listed.** It contains only `functionSignatures.json`
  (tab-completion metadata), not callable code, so it stays off the path.
- **`layoutdoc` → `examples` group (borderline call).** The folder is primarily
  MATLAB help-browser documentation (HTML pages, `info.xml`, `helptoc.xml`,
  `helpsearch-v4_en`), which would normally stay off the path entirely. But it also
  ships the toolbox's runnable example scripts (`galleryBrowser.m`, `dockExample.m`,
  `tabPanelExample.m`, `minimizeExample.m`, `callbackExample.m`, `guideApp.m`,
  `appDesignerApp.mlapp`, etc.) that the doc pages tell users to run, so I exposed
  the top folder as the opt-in `examples` group rather than omitting it.
- **No author setup script and no test suite** anywhere in the tree, so there is
  nothing to mirror and no `tests` group.
- **Metadata sources (all from within the repo):** version 2.4.2 from
  `layout/Contents.m` ("Version 2.4.2 (R2025a) 04-Sep-2025"); license identified as
  BSD-2-Clause from the text of `license.txt`; homepage is the File Exchange URL the
  docs themselves link to (`layoutdoc/WhatIsGUILayoutToolbox.html`). No repository
  URL is stated in the sources, so that field is blank.
