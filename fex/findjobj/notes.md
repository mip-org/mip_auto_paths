# Notes

- Flat package: the repo root contains only `findjobj.m`, `findjobj_fast.m`, `license.txt`, and `findjobj.png`. Both `.m` files are user-callable functions living at the root, so `paths` is just `.`. No tests, demos, or docs folders exist, so `extra_paths` is omitted.
- `findjobj.png` is a screenshot/image, not runtime data; it lives at the root anyway so it rides along with the root path entry — nothing to decide there.
- Version: taken from the `$Revision: 1.53 $` marker in `findjobj.m` (dated 2019-12-15, matching the latest change-log entry). There is no other version declaration in the package.
- License: `license.txt` is the standard 3-clause BSD text (Copyright 2007, Yair Altman), so SPDX `BSD-3-Clause`.
- Homepage: used the author's documentation URL cited in the help text (`https://undocumentedmatlab.com/articles/findjobj`). The file also references its File Exchange page (objectId 14317) for update checks, but the undocumentedmatlab article is the URL the author presents as the package's documentation. No source repository URL appears in the package, so `repository` is blank.
