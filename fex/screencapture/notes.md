# Notes

- Flat single-directory package: `screencapture.m` at the root is the only MATLAB code, so `paths` is just `.`. There are no subdirectories, tests, or examples, so no `extra_paths`.
- `ImageSelection.class` (with its `ImageSelection.java` source) is a Java helper used for clipboard export. It does not need a MATLAB path entry: `screencapture.m` adds its own directory to the Java classpath at runtime via `javaaddpath(fileparts(mfilename('fullpath')))`, which works as long as the root is on the MATLAB path.
- `ScreenCapture.png` is just a screenshot/thumbnail; nothing depends on it.
- Version taken as 1.20 from the release history in the file header (1.20, 2022-12-04).
- License is a custom "free use with attribution" statement in the file header, not an identifiable SPDX license, so the field is left blank.
- Homepage set to the UndocumentedMatlab article URL cited in the file header ("Technical description"); no repository URL is given in the sources, so that field is blank.
