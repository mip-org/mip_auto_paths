function [paths, extraPaths] = auto_determine_paths(pkgDir)
%AUTO_DETERMINE_PATHS   Heuristically determine which directories of a
%package should be added to the MATLAB path, and which belong in optional
%extra_paths groups.
%
% Args:
%   pkgDir - Absolute or relative path to the package root directory.
%
% Returns:
%   paths      - Cell array of directory paths relative to pkgDir. The root
%                itself is included as '.' when appropriate.
%   extraPaths - Struct mapping group name ('tests', 'examples') to a cell
%                array of directory paths. Used to populate mip.yaml's
%                `extra_paths` field.
%
% Strategy, in priority order:
%   1. Mirror the package's own path-setup script (startup*/setup*/
%      install*/import*/init*/*_path). Packagers write mip.yaml by reading
%      these, so parsing addpath/genpath calls reproduces their choices.
%   2. If the root contains only demo scripts, mirror the addpath calls in
%      those demos: the script users run first defines the path.
%   3. If several root library files call addpath themselves, the package
%      manages its own path at runtime (e.g. SPM): root only.
%   4. Otherwise walk the tree with skip heuristics.
%
% In every tier, top-level test/example dirs are routed to extraPaths
% groups rather than the main path list.

pkgDir = char(pkgDir);
pkgDir = regexprep(pkgDir, '[/\\]+$', '');

rootInfo = classify_root_mfiles(pkgDir);

% --- Tier 1: mirror path-setup scripts.
entries = {};
for k = 1:numel(rootInfo.setupFiles)
    entries = [entries, parse_addpath_calls( ...
        fullfile(pkgDir, rootInfo.setupFiles{k}), pkgDir)]; %#ok<AGROW>
end

% --- Tier 2: root is demo-only; the demos' addpath calls define the path.
if isempty(entries) && ~isempty(rootInfo.demoFiles) && ...
        isempty(rootInfo.runtimeFiles)
    for k = 1:numel(rootInfo.demoFiles)
        entries = [entries, parse_addpath_calls( ...
            fullfile(pkgDir, rootInfo.demoFiles{k}), pkgDir)]; %#ok<AGROW>
    end
    % A demo adding the root itself is just making itself runnable.
    entries = entries(~cellfun(@(e) strcmp(e.dir, '.'), entries));
end

% Dirs found by a recursive setup-script expansion ("add everything under
% here") are kept verbatim; only explicitly-listed dirs get routed into
% extra_paths groups by name.
protectedPaths = {};
if ~isempty(entries)
    [paths, protectedPaths] = expand_mirrored_entries(pkgDir, entries);
    % Setup scripts list dirs verbatim; the root also belongs on the path
    % when it carries runtime code (or a Contents.m toolbox index).
    if (~isempty(rootInfo.runtimeFiles) || rootInfo.hasContents) && ...
            ~any(strcmp(paths, '.')) && ~any(strcmp(protectedPaths, '.'))
        paths = [{'.'}, paths];
    end
elseif numel(rootInfo.selfManagingFiles) >= 2
    % --- Tier 3: the package addpaths its own subdirs at runtime.
    paths = {'.'};
else
    % --- Tier 4: heuristic walk.
    opts = struct('variantRule', true, 'skipGroupish', true);
    paths = walk(pkgDir, pkgDir, {}, {}, opts);
    paths = filter_demo_support_dirs(pkgDir, paths);
    if rootInfo.hasContents && ~any(strcmp(paths, '.'))
        paths = [{'.'}, paths];
    end
end

[paths, extraPaths] = route_group_dirs(pkgDir, paths, protectedPaths);
[paths, extraPaths] = add_toolbox_doc_dirs(pkgDir, paths, extraPaths);

% A package must expose at least one path; when nothing qualifies (e.g. the
% only MATLAB content is an entry-point script at the root), use the root.
if isempty(paths)
    paths = {'.'};
end

[~, idx] = unique(paths, 'stable');
paths = paths(idx);
end


% ======================================================================
% Root classification
% ======================================================================

function info = classify_root_mfiles(pkgDir)
% Partition the root-level .m files into setup scripts, demo scripts,
% build-only scripts, runtime library files, and (a subset of runtime)
% files that addpath their own subdirectories at runtime.
info = struct();
info.setupFiles = {};
info.demoFiles = {};
info.runtimeFiles = {};
info.selfManagingFiles = {};
info.hasContents = false;

entries = dir(pkgDir);
for k = 1:numel(entries)
    e = entries(k);
    if e.isdir, continue; end
    [~, ~, ext] = fileparts(e.name);
    if ~strcmpi(ext, '.m'), continue; end
    if strcmpi(e.name, 'Contents.m')
        % A toolbox index means `help <pkg>` works from the root.
        info.hasContents = true;
    end
    if is_demo_file(e.name)
        info.demoFiles{end+1} = e.name;
    elseif is_setup_script(e.name)
        info.setupFiles{end+1} = e.name;
    elseif is_build_only_script(e.name)
        % ignore
    else
        info.runtimeFiles{end+1} = e.name;
        if count_addpath_lines(fullfile(pkgDir, e.name)) >= 2
            info.selfManagingFiles{end+1} = e.name;
        end
    end
end
end


function txt = read_text_file(file)
% fileread + CRLF normalization. Windows-authored sources (common on File
% Exchange) leave a trailing CR on every line when split on '\n' alone,
% which silently breaks line-anchored regexes ($ anchors) everywhere else
% in this file. Built via char(13)/char(10): sprintf does not expand \r
% to an actual carriage-return byte the way it expands \n to a newline.
txt = fileread(file);
cr = char(13);
lf = char(10);
txt = strrep(txt, [cr lf], lf);
txt = strrep(txt, cr, lf);
end


function tf = is_setup_script(name)
[~, base, ~] = fileparts(name);
baseL = lower(base);
patterns = {'^startup', '^setup', '^install', '^import', '^init', ...
            '_startup$', '_setup$', '_install$', '_path$', '_paths$', ...
            'path$'};
tf = false;
for k = 1:numel(patterns)
    if ~isempty(regexp(baseL, patterns{k}, 'once'))
        tf = true; return;
    end
end
end


function tf = is_demo_file(name)
[~, base, ~] = fileparts(name);
baseL = lower(base);
markers = {'demo', 'example', 'tutorial'};
tf = false;
for k = 1:numel(markers)
    if ~isempty(strfind(baseL, markers{k}))
        tf = true; return;
    end
end
end


function n = count_addpath_lines(file)
n = 0;
txt = read_text_file(file);
lines = strsplit(txt, sprintf('\n'));
for k = 1:numel(lines)
    line = char(strtrim(lines{k}));
    if startsWith(line, '%'), continue; end
    if ~isempty(regexp(line, 'addpath\s*\(', 'once'))
        n = n + 1;
    end
end
end


% ======================================================================
% Tier 1/2: mirroring addpath calls in setup / demo scripts
% ======================================================================

function entries = parse_addpath_calls(file, pkgDir)
% Extract path entries from addpath()/path-list assignments in a script.
% Each entry is struct('dir', rel, 'recursive', tf, 'exclude', {..}).
% Handles:
%   addpath('lit') / addpath 'lit' / addpath(fullfile(v,'a','b'))
%   addpath([v 'lit']) and addpath([v, filesep, 'lit'])
%   addpath(pwd), addpath(genpath(pwd)) with cd('..')/cd('sub') tracking
%   addpath(genpath('lit')), genpath_variant(root, {'ex1','ex2'})
%   somepathvar = { 'a', 'b', ... }   (cell list of dir literals)
entries = {};
bracketVarNames = {};
bracketVarContents = {};
txt = read_text_file(file);
lines = collapse_continuations(strsplit(txt, sprintf('\n')));
curdir = '.';

for k = 1:numel(lines)
    line = char(strtrim(lines{k}));
    if isempty(line) || startsWith(line, '%'), continue; end
    pct = strfind(line, '%');
    if ~isempty(pct)
        line = line(1:pct(1)-1);  % good enough: literals with % are rare
    end

    % cd tracking (function-call or command syntax)
    tok = regexp(line, '^cd\s*\(\s*''([^'']+)''\s*\)', 'tokens', 'once');
    if isempty(tok)
        tok = regexp(line, '^cd\s+([^\s;()]+)\s*;?\s*$', 'tokens', 'once');
    end
    if ~isempty(tok)
        curdir = apply_cd(curdir, strip_quotes(tok{1}));
        continue;
    end

    % cell list of dir names assigned to a path-ish variable
    tok = regexp(line, '^\w*path\w*\s*=\s*\{([^}]*)\}', 'tokens', 'once');
    if ~isempty(tok)
        lits = regexp(tok{1}, '''([^'']+)''', 'tokens');
        for j = 1:numel(lits)
            entries = [entries, make_entry( ...
                join_rel(curdir, lits{j}{1}), false, {})]; %#ok<AGROW>
        end
        continue;
    end

    % Bracket-list assignment to any variable: candidate for the
    % path(var, path) idiom below (e.g. FSDA's addFSDA2path.m). Stored
    % regardless of name; only acted on if that same variable is later
    % passed to path(...).
    tok = regexp(line, '^(\w+)\s*=\s*\[(.*)\]\s*;?\s*$', 'tokens', 'once');
    if ~isempty(tok)
        bracketVarNames{end+1} = tok{1}; %#ok<AGROW>
        bracketVarContents{end+1} = tok{2}; %#ok<AGROW>
        continue;
    end

    % path(var, path) / path(var): the low-level alternative to iterative
    % addpath() calls -- a semicolon-joined path-list string is built up
    % (segments separated by a literal ';' inside the quoted literals,
    % continuation pieces like 'datasets' + f + 'regression;' joined by
    % filesep) and installed in one call.
    tok = regexp(line, '^path\s*\(\s*(\w+)\s*(?:,\s*path\s*)?\)\s*;?\s*$', ...
                 'tokens', 'once');
    if ~isempty(tok)
        hit = find(strcmp(tok{1}, bracketVarNames), 1, 'last');
        if ~isempty(hit)
            entries = [entries, ...
                       process_path_string_literal(bracketVarContents{hit})]; %#ok<AGROW>
        end
        continue;
    end

    % addpath calls (there may be several statements on one line)
    calls = regexp(line, 'addpath\s*(\([^;]*\)|\s+''[^'']+''|\s+[^\s;,()]+)', ...
                   'tokens');
    for j = 1:numel(calls)
        arg = char(strtrim(calls{j}{1}));
        e = parse_one_addpath_arg(arg, curdir, file, pkgDir);
        entries = [entries, e]; %#ok<AGROW>
    end

    % A genpath built outside an addpath call (p = genpath_x(root, ...);
    % addpath(p)) still describes the path being assembled.
    if isempty(calls) && isempty(strfind(line, 'rmpath'))
        gp = regexp(line, '(genpath\w*\s*\(.*\))', 'tokens', 'once');
        if ~isempty(gp)
            e = parse_one_addpath_arg(char(gp{1}), curdir, file, pkgDir);
            entries = [entries, e]; %#ok<AGROW>
        end
    end
end
end


function entries = parse_one_addpath_arg(arg, curdir, file, pkgDir)
entries = {};
arg = char(arg);
if startsWith(arg, '(')
    arg = arg(2:end);
    if endsWith(arg, ')'), arg = arg(1:end-1); end
end
arg = strtrim(arg);

recursive = false;
excludes = {};

% genpath / genpath-variant wrapper?
tok = regexp(arg, '^(genpath\w*)\s*\((.*)\)\s*$', 'tokens', 'once');
if ~isempty(tok)
    recursive = true;
    helper = tok{1};
    inner = tok{2};
    % excludes listed at the call site: genpath_x(root, {'a','b'})
    ex = regexp(inner, '\{([^}]*)\}', 'tokens', 'once');
    if ~isempty(ex)
        lits = regexp(ex{1}, '''([^'']+)''', 'tokens');
        for j = 1:numel(lits), excludes{end+1} = lits{j}{1}; end %#ok<AGROW>
        inner = regexprep(inner, ',.*$', '');
    end
    % excludes hardcoded in a local helper (e.g. FLAM's genpath_ex.m):
    % collect literals compared against dir names via strcmp/strcmpi.
    if ~strcmp(helper, 'genpath')
        helperFile = fullfile(fileparts(file), [helper '.m']);
        if exist(helperFile, 'file')
            htxt = read_text_file(helperFile);
            lits = regexp(htxt, 'strcmpi?\s*\(\s*\w+\s*,\s*''([^'']+)''\s*\)', ...
                          'tokens');
            for j = 1:numel(lits), excludes{end+1} = lits{j}{1}; end %#ok<AGROW>
        end
    end
    arg = strtrim(inner);
end

if ~isempty(regexp(arg, '^pwd(\(\s*\))?$', 'once'))
    entries = [entries, make_entry(curdir, recursive, excludes)];
    return;
end

% genpath(someRootVar): in a root-level setup script an unresolvable
% genpath root argument nearly always means the package root itself.
if recursive && ~isempty(regexp(arg, '^\w+$', 'once'))
    entries = [entries, make_entry(curdir, recursive, excludes)];
    return;
end

% fullfile(var, 'a', 'b') -> a/b
tok = regexp(arg, '^fullfile\s*\((.*)\)\s*$', 'tokens', 'once');
if ~isempty(tok)
    lits = regexp(tok{1}, '''([^'']+)''', 'tokens');
    if ~isempty(lits)
        parts = cellfun(@(c) c{1}, lits, 'UniformOutput', false);
        entries = [entries, make_entry( ...
            join_rel(curdir, strjoin(parts, '/')), recursive, excludes)];
    end
    return;
end

% [var 'lit'] or [var, filesep, 'lit'] -> lit ; plain 'lit'
lits = regexp(arg, '''([^'']+)''', 'tokens');

% addpath('a', 'b', ...): several independent directory arguments, not a
% bracket-concatenated single path. Distinguished from [var 'lit']-style
% concatenation by requiring the raw arg to be nothing but the quoted
% literals themselves, comma/whitespace-separated (no bracket, no var).
if numel(lits) >= 2 && ~startsWith(arg, '[')
    stripped = regexprep(arg, '''[^'']*''', '');
    stripped = regexprep(stripped, '[\s,]', '');
    if isempty(stripped)
        for j = 1:numel(lits)
            entries = [entries, make_entry(join_rel(curdir, lits{j}{1}), ...
                                           recursive, excludes)]; %#ok<AGROW>
        end
        return;
    end
end

if numel(lits) == 1
    entries = [entries, make_entry(join_rel(curdir, lits{1}{1}), ...
                                recursive, excludes)];
elseif isempty(lits) && ~isempty(regexp(arg, '^[\w.][\w./+@-]*$', 'once')) ...
        && isempty(regexp(arg, '^\w+$', 'once'))
    % bare command-syntax path token like ./chunkie (but not a variable)
    entries = [entries, make_entry(join_rel(curdir, arg), recursive, excludes)];
end
% A bare variable we can't resolve is dropped.
end


function out = collapse_continuations(lines)
% Join MATLAB "..." continuation lines into single logical lines.
out = {};
buf = '';
for k = 1:numel(lines)
    line = char(lines{k});
    stripped = strtrim(line);
    if startsWith(stripped, '%')
        if isempty(buf), out{end+1} = line; end %#ok<AGROW>
        continue;
    end
    dots = regexp(line, '\.\.\..*$', 'once');
    if ~isempty(dots)
        buf = [buf, line(1:dots-1), ' ']; %#ok<AGROW>
    else
        out{end+1} = [buf, line]; %#ok<AGROW>
        buf = '';
    end
end
if ~isempty(buf)
    out{end+1} = buf;
end
end


function entries = process_path_string_literal(content)
% Parse a bracket expression like
%   [FSroot ';' FSroot f 'multivariate;' FSroot f 'datasets' f 'regression;']
% into path entries. Quoted literals are read in order; a literal ending in
% ';' (the path separator baked into the string) closes out one entry,
% built by joining it with any preceding un-terminated literal fragments
% (e.g. 'datasets' then 'regression;' -> 'datasets/regression'). A bare
% ';' with nothing before it denotes the root itself.
entries = {};
lits = regexp(content, '''([^'']*)''', 'tokens');
buffer = {};
for i = 1:numel(lits)
    lit = lits{i}{1};
    hasSemi = endsWith(lit, ';');
    if hasSemi
        lit = lit(1:end-1);
    end
    if ~isempty(lit)
        buffer{end+1} = lit; %#ok<AGROW>
    end
    if hasSemi
        if isempty(buffer)
            rel = '.';
        else
            rel = strjoin(buffer, '/');
        end
        entries = [entries, make_entry(rel, false, {})]; %#ok<AGROW>
        buffer = {};
    end
end
if ~isempty(buffer)
    entries = [entries, make_entry(strjoin(buffer, '/'), false, {})]; %#ok<AGROW>
end
end


function e = make_entry(rel, recursive, excludes)
rel = strrep(rel, '\', '/');
rel = regexprep(rel, '^\./', '');
rel = regexprep(rel, '/+$', '');
rel = regexprep(rel, '^/+', '');
if isempty(rel), rel = '.'; end
e = struct('dir', rel, 'recursive', recursive, 'exclude', {excludes});
e = {e};
end


function d = apply_cd(curdir, target)
target = strrep(target, '\', '/');
if startsWith(target, '/')
    d = curdir;  % absolute cd: out of package scope, keep as-is
    return;
end
parts = strsplit(target, '/');
if strcmp(curdir, '.'), cur = {}; else, cur = strsplit(curdir, '/'); end
for k = 1:numel(parts)
    p = parts{k};
    if isempty(p) || strcmp(p, '.')
        continue;
    elseif strcmp(p, '..')
        if ~isempty(cur), cur(end) = []; end
    else
        cur{end+1} = p; %#ok<AGROW>
    end
end
if isempty(cur), d = '.'; else, d = strjoin(cur, '/'); end
end


function s = strip_quotes(s)
s = regexprep(s, '^''|''$', '');
end


function r = join_rel(curdir, rel)
rel = strrep(rel, '\', '/');
rel = regexprep(rel, '^\./', '');
if strcmp(curdir, '.')
    r = rel;
else
    r = [curdir '/' rel];
end
end


function [litPaths, recPaths] = expand_mirrored_entries(pkgDir, entries)
% Turn parsed entries into flat, existing-dir path lists. Recursive
% entries are expanded faithfully (any dir containing .m files), matching
% how mip expands `recursive: true`, minus vendored checkouts. Duplicate
% recursive dirs (e.g. if/else branches of a setup script) are merged
% with the union of their excludes.
litPaths = {};
recDirs = {};
recExcludes = {};
for k = 1:numel(entries)
    e = entries{k};
    full = fullfile(pkgDir, e.dir);
    if strcmp(e.dir, '.'), full = pkgDir; end
    if ~exist(full, 'dir'), continue; end
    if is_under_vendored(pkgDir, e.dir), continue; end
    if ~e.recursive && is_mex_build_dir(full, e.dir), continue; end
    if ~e.recursive && ~strcmp(e.dir, '.') && is_skip_name(last_segment(e.dir))
        % Non-runtime material (doc/build/dev-toolchain dirs) stays off the
        % path even when the author's own setup script adds it.
        continue;
    end
    if e.recursive
        hit = find(strcmp(e.dir, recDirs));
        if isempty(hit)
            recDirs{end+1} = e.dir; %#ok<AGROW>
            recExcludes{end+1} = e.exclude; %#ok<AGROW>
        else
            h = hit(1);
            merged = recExcludes{h};
            for x = 1:numel(e.exclude)
                if ~any(strcmp(e.exclude{x}, merged))
                    merged{end+1} = e.exclude{x}; %#ok<AGROW>
                end
            end
            recExcludes{h} = merged;
        end
    else
        litPaths{end+1} = e.dir; %#ok<AGROW>
    end
end
recPaths = {};
for k = 1:numel(recDirs)
    full = fullfile(pkgDir, recDirs{k});
    if strcmp(recDirs{k}, '.'), full = pkgDir; end
    recPaths = [recPaths, expand_recursive(pkgDir, full, ...
                                           recExcludes{k})]; %#ok<AGROW>
end
end


function tf = is_mex_build_dir(dirPath, rel)
% True for a dir named mex/ holding C/C++ sources with no .m wrapper stubs
% sharing a basename (contrast: gptoolbox's mex/ pairs foo.m with foo.cpp).
% Setup scripts addpath such dirs to pick up locally-built binaries, but a
% packaged install ships no binaries there.
tf = false;
parts = strsplit(rel, '/');
if ~strcmpi(parts{end}, 'mex'), return; end
entries = dir(dirPath);
cBases = {};
mBases = {};
for k = 1:numel(entries)
    e = entries(k);
    if e.isdir, continue; end
    [~, base, ext] = fileparts(e.name);
    if any(strcmpi(ext, {'.c', '.cpp', '.cc', '.cxx', '.f', '.f90'}))
        cBases{end+1} = lower(base); %#ok<AGROW>
    elseif strcmpi(ext, '.m') && ~is_build_only_script(e.name)
        mBases{end+1} = lower(base); %#ok<AGROW>
    end
end
if isempty(cBases), return; end
for k = 1:numel(mBases)
    if any(strcmp(mBases{k}, cBases))
        return;
    end
end
tf = true;
end


function s = last_segment(rel)
slash = find(rel == '/', 1, 'last');
if isempty(slash), s = rel; else, s = rel(slash+1:end); end
end


function tf = is_under_vendored(pkgDir, rel)
% True if rel or any ancestor of rel is a vendored checkout.
tf = false;
if strcmp(rel, '.'), return; end
parts = strsplit(rel, '/');
cur = pkgDir;
for k = 1:numel(parts)
    cur = fullfile(cur, parts{k});
    if is_vendored_dir(cur, parts{k})
        tf = true; return;
    end
end
end


function paths = expand_recursive(root, dirPath, excludes)
paths = {};
entries = dir(dirPath);
hasM = false;
for k = 1:numel(entries)
    e = entries(k);
    if ~e.isdir && endsWith(lower(e.name), '.m')
        hasM = true; break;
    end
end
if hasM
    paths{end+1} = relpath(root, dirPath);
end
for k = 1:numel(entries)
    e = entries(k);
    if ~e.isdir, continue; end
    if any(strcmp(e.name, {'.', '..'})), continue; end
    if e.name(1) == '.' || e.name(1) == '@' || e.name(1) == '+', continue; end
    if strcmpi(e.name, 'private'), continue; end
    if any(strcmpi(e.name, excludes)), continue; end
    if is_vendored_dir(fullfile(dirPath, e.name), e.name), continue; end
    paths = [paths, expand_recursive(root, fullfile(dirPath, e.name), ...
                                     excludes)]; %#ok<AGROW>
end
end


% ======================================================================
% Group routing (all tiers)
% ======================================================================

function [paths, extraPaths] = route_group_dirs(pkgDir, paths, protectedPaths)
% Split candidate paths into main paths and extra_paths groups, then scan
% top-level dirs for test/example groups not already on the main path.
% protectedPaths stay on the main path regardless of their names.
extraPaths = struct();

keep = true(1, numel(paths));
for i = 1:numel(paths)
    p = paths{i};
    if strcmp(p, '.'), continue; end
    top = strsplit(p, '/');
    top = top{1};
    if is_testish_name(top)
        g = 'tests';
    elseif is_demoish_name(top)
        g = 'examples';
        if ~dir_has_matlab_content(fullfile(pkgDir, top))
            % A demo-named dir the author's own script adds (e.g. FSDA's
            % FSDAdemos) but which holds no MATLAB content at all (just a
            % Demos-browser registration file, published HTML, ...) is
            % omitted entirely, not exposed as an empty opt-in group.
            keep(i) = false;
            continue;
        end
    else
        continue;
    end
    keep(i) = false;
    if ~isfield(extraPaths, g), extraPaths.(g) = {}; end
    extraPaths.(g){end+1} = p;
end
mirroredGroups = ~isempty(fieldnames(extraPaths));
paths = [paths(keep), protectedPaths];

% Scan top-level dirs for group candidates not covered by the main paths.
% When the root is a pure wrapper (no code of its own, a single code dir
% holding the whole toolbox), that dir plays the role of the root: its
% children are scanned for groups as well.
scanRoots = {struct('dir', pkgDir, 'prefix', '')};
wrapper = wrapper_root_dir(pkgDir, paths);
if ~isempty(wrapper)
    scanRoots{end+1} = struct('dir', fullfile(pkgDir, wrapper), ...
                              'prefix', [wrapper '/']);
end

candNames = {};
candPrefixes = {};
for r = 1:numel(scanRoots)
    es = dir(scanRoots{r}.dir);
    for k = 1:numel(es)
        if ~es(k).isdir, continue; end
        if any(strcmp(es(k).name, {'.', '..'})), continue; end
        candNames{end+1} = es(k).name; %#ok<AGROW>
        candPrefixes{end+1} = scanRoots{r}.prefix; %#ok<AGROW>
    end
end
for k = 1:numel(candNames)
    e = struct('name', candNames{k});
    rel = [candPrefixes{k} e.name];
    covered = false;
    for i = 1:numel(paths)
        p = paths{i};
        if strcmp(p, rel) || startsWith(p, [rel '/'])
            covered = true; break;
        end
    end
    if covered, continue; end
    if is_testish_name(e.name)
        g = 'tests';
    elseif is_demoish_name(e.name)
        g = 'examples';
    else
        continue;
    end
    if isfield(extraPaths, g) && mirroredGroups
        continue;  % the setup script's version of this group wins
    end
    sub = fullfile(pkgDir, rel);
    if strcmp(g, 'tests')
        % Test suites need their helper subdirs on the path: walk (without
        % the main walk's test/demo-name skips or the variant rule).
        opts = struct('variantRule', false, 'skipGroupish', false);
        found = walk(pkgDir, sub, {}, {}, opts);
    else
        % Example groups are for browsing: the top dir only. It must hold
        % MATLAB-facing content (scripts, .mat data, GUI/model files) --
        % an examples dir of C or Fortran sources is not a MATLAB group.
        if dir_has_matlab_content(sub)
            found = {relpath(pkgDir, sub)};
        else
            found = {};
        end
    end
    if ~isempty(found)
        if ~isfield(extraPaths, g), extraPaths.(g) = {}; end
        extraPaths.(g) = [extraPaths.(g), found];
    end
end

for g = fieldnames(extraPaths)'
    [~, idx] = unique(extraPaths.(g{1}), 'stable');
    extraPaths.(g{1}) = extraPaths.(g{1})(idx);
end
end


function wrapper = wrapper_root_dir(pkgDir, paths)
% If the package root is a pure wrapper -- no runtime .m files and exactly
% one visible directory, which carries the whole toolbox -- return that
% directory's name; else ''. Such a dir stands in for the root, e.g. a FEX
% zip shaped as license.txt + Toolbox/{code, test, demo}.
wrapper = '';
if any(strcmp(paths, '.')), return; end
entries = dir(pkgDir);
dirs = {};
for k = 1:numel(entries)
    e = entries(k);
    if any(strcmp(e.name, {'.', '..'})), continue; end
    if e.name(1) == '.', continue; end
    if e.isdir
        dirs{end+1} = e.name; %#ok<AGROW>
    else
        [~, ~, ext] = fileparts(e.name);
        if strcmpi(ext, '.m') || is_mex_ext(ext)
            return;  % code at the root: not a wrapper
        end
    end
end
if numel(dirs) == 1
    wrapper = dirs{1};
end
end


function [paths, extraPaths] = add_toolbox_doc_dirs(pkgDir, paths, extraPaths)
% MathWorks toolbox convention: documentation for toolbox dir <X> ships in a
% sibling dir <X>doc. When that dir is pure documentation (markup only, no
% runnable MATLAB files), the doc browser needs it on the default path, so
% it rides along. When it also bundles runnable example/app scripts, treat
% it like any other example content: opt-in via the `examples` group.
extra = {};
exGroup = {};
for i = 1:numel(paths)
    p = paths{i};
    if strcmp(p, '.') || any(p == '/'), continue; end
    docName = [p 'doc'];
    docDir = fullfile(pkgDir, docName);
    if ~exist(docDir, 'dir') || any(strcmp(docName, paths))
        continue;
    end
    if has_runnable_matlab_files(docDir)
        exGroup{end+1} = docName; %#ok<AGROW>
    else
        extra{end+1} = docName; %#ok<AGROW>
    end
end
paths = [paths, extra];
if ~isempty(exGroup)
    if ~isfield(extraPaths, 'examples'), extraPaths.examples = {}; end
    extraPaths.examples = [extraPaths.examples, exGroup];
end
end


function tf = is_function_file(file)
% True if the file's first non-comment, non-blank line is a function
% declaration, as opposed to a top-level script. Distinguishes a real
% callable example (function dockExample()) from MATLAB "publish"-style
% narrative doc source, which conventionally opens with a %% section
% title and prose, never a function signature.
txt = read_text_file(file);
lines = strsplit(txt, sprintf('\n'));
tf = false;
for k = 1:numel(lines)
    line = char(strtrim(lines{k}));
    if isempty(line) || startsWith(line, '%'), continue; end
    tf = ~isempty(regexp(line, '^function\b', 'once'));
    return;
end
end


function tf = is_toolbox_doc_sibling(dirPath, name)
% True if `name` looks like the doc-companion of a sibling directory (e.g.
% layoutdoc next to layout, docmakerdoc next to docmaker) -- a MathWorks
% toolbox convention. The heuristic walk defers such dirs to the
% content-based add_toolbox_doc_dirs post-processing step instead of
% absorbing them as ordinary code directories.
nlow = lower(name);
if ~endsWith(nlow, 'doc') || strcmpi(nlow, 'doc')
    tf = false; return;
end
base = name(1:end-3);
tf = ~isempty(base) && exist(fullfile(dirPath, base), 'dir') ~= 0;
end


function tf = has_runnable_matlab_files(dirPath)
% True if dirPath (recursively) contains a runnable MATLAB entry point --
% a .m script/function (not just Contents.m), a .mlapp, or a .mlx live
% script -- as opposed to pure documentation markup (.md/.html/.xml/...).
tf = false;
entries = dir(dirPath);
for k = 1:numel(entries)
    e = entries(k);
    if any(strcmp(e.name, {'.', '..'})), continue; end
    if e.isdir
        if has_runnable_matlab_files(fullfile(dirPath, e.name))
            tf = true; return;
        end
    else
        [~, ~, ext] = fileparts(e.name);
        if strcmpi(ext, '.mlapp') || strcmpi(ext, '.mlx')
            tf = true; return;
        end
        if strcmpi(ext, '.m') && ~is_build_only_script(e.name) && ...
                is_function_file(fullfile(dirPath, e.name))
            tf = true; return;
        end
    end
end
end


function tf = dir_has_matlab_content(dirPath)
% True if the dir (recursively) holds MATLAB-facing files.
exts = {'.m', '.mlx', '.mat', '.fig', '.guifile', '.slx', '.mdl', '.p'};
entries = dir(dirPath);
tf = false;
for k = 1:numel(entries)
    e = entries(k);
    if any(strcmp(e.name, {'.', '..'})), continue; end
    if e.isdir
        if dir_has_matlab_content(fullfile(dirPath, e.name))
            tf = true; return;
        end
    else
        [~, ~, ext] = fileparts(e.name);
        if any(strcmpi(ext, exts))
            tf = true; return;
        end
    end
end
end


% ======================================================================
% Tier 4: heuristic walk
% ======================================================================

function paths = walk(root, dirPath, extraSkip, paths, opts)
entries = dir(dirPath);

mFiles = {};
hasSpecial = false;  % @class / +namespace / private subfolder
for k = 1:numel(entries)
    e = entries(k);
    if e.isdir
        if is_namespace_or_class(e.name)
            hasSpecial = true;
        elseif strcmpi(e.name, 'private')
            hasSpecial = true;
        end
    else
        [~, ~, ext] = fileparts(e.name);
        if strcmpi(ext, '.m')
            mFiles{end+1} = e.name; %#ok<AGROW>
        elseif is_mex_ext(ext)
            mFiles{end+1} = e.name; %#ok<AGROW>
        end
    end
end

include = hasSpecial || ~isempty(mFiles);

% At the package root, demo scripts don't make the root a runtime dir.
isRoot = strcmp(root, dirPath);

% Filter out directories whose only .m files are development / build
% scripts. If that filter empties the .m list and there's no special
% folder, skip.
if include && ~hasSpecial
    keep = false;
    for k = 1:numel(mFiles)
        if is_build_only_script(mFiles{k})
            continue;
        end
        if isRoot && (is_demo_file(mFiles{k}) || is_setup_script(mFiles{k}))
            continue;
        end
        keep = true;
        break;
    end
    include = keep;
end

if include
    paths{end+1} = relpath(root, dirPath); %#ok<AGROW>
end

% Which sibling dirs are mutually-exclusive variants (identical .m sets)?
% Only applied on the main walk: test suites legitimately mirror the same
% test filenames across per-class dirs.
if opts.variantRule
    variantNames = find_variant_siblings(dirPath, entries);
else
    variantNames = {};
end

for k = 1:numel(entries)
    e = entries(k);
    if ~e.isdir, continue; end
    if any(strcmp(e.name, {'.', '..'})), continue; end
    if is_namespace_or_class(e.name), continue; end
    if strcmpi(e.name, 'private'), continue; end
    if is_skip_name(e.name), continue; end
    if any(strcmpi(e.name, extraSkip)), continue; end
    if opts.skipGroupish && is_testish_name(e.name), continue; end
    if opts.skipGroupish && is_demoish_name(e.name), continue; end
    if opts.skipGroupish && strcmp(root, dirPath) && ...
            is_toolbox_doc_sibling(dirPath, e.name), continue; end
    if is_platform_dir(e.name), continue; end
    if any(strcmp(e.name, variantNames)), continue; end
    if is_vendored_dir(fullfile(dirPath, e.name), e.name), continue; end
    paths = walk(root, fullfile(dirPath, e.name), extraSkip, paths, opts);
end
end


function names = find_variant_siblings(dirPath, entries)
% Sibling dirs with identical non-empty .m filename sets are alternative
% variants (grid types, prebuilt flavors): none belong on the path, since
% they would shadow each other.
names = {};
sets = {};
dnames = {};
for k = 1:numel(entries)
    e = entries(k);
    if ~e.isdir || any(strcmp(e.name, {'.', '..'})), continue; end
    if e.name(1) == '.' || e.name(1) == '@' || e.name(1) == '+', continue; end
    sub = dir(fullfile(dirPath, e.name));
    ms = {};
    for j = 1:numel(sub)
        if ~sub(j).isdir && endsWith(lower(sub(j).name), '.m')
            ms{end+1} = lower(sub(j).name); %#ok<AGROW>
        end
    end
    if isempty(ms), continue; end
    sets{end+1} = strjoin(sort(ms), '|'); %#ok<AGROW>
    dnames{end+1} = e.name; %#ok<AGROW>
end
for k = 1:numel(sets)
    if sum(strcmp(sets{k}, sets)) >= 2
        names{end+1} = dnames{k}; %#ok<AGROW>
    end
end
end


function paths = filter_demo_support_dirs(pkgDir, paths)
% Drop a candidate dir P when every .m file in P's own parent directory
% that addpath's P is either a demo/example/tutorial script (e.g. a
% vendored mesh loader used only by a demo) or a short, single-purpose
% "add this optional directory to the path" loader function (e.g. an
% addPIS-style helper the user calls deliberately to opt into an extra
% feature). Such dirs are opt-in extras, not part of the default path.
% A dir with no addpath references anywhere, or with at least one
% reference from ordinary library code, is kept.
keep = true(1, numel(paths));
for i = 1:numel(paths)
    p = paths{i};
    if strcmp(p, '.'), continue; end
    slash = find(p == '/', 1, 'last');
    if isempty(slash)
        parentDir = pkgDir;
        base = p;
    else
        parentDir = fullfile(pkgDir, p(1:slash-1));
        base = p(slash+1:end);
    end
    if ~exist(parentDir, 'dir'), continue; end

    mNames = {};
    entries = dir(parentDir);
    for k = 1:numel(entries)
        e = entries(k);
        if ~e.isdir && endsWith(lower(e.name), '.m')
            mNames{end+1} = e.name; %#ok<AGROW>
        end
    end

    refs = {};
    for k = 1:numel(mNames)
        txt = read_text_file(fullfile(parentDir, mNames{k}));
        lines = strsplit(txt, sprintf('\n'));
        for L = 1:numel(lines)
            if ~isempty(strfind(lines{L}, 'addpath')) && ...
               ~isempty(strfind(lines{L}, base))
                refs{end+1} = fullfile(parentDir, mNames{k}); %#ok<AGROW>
                break;
            end
        end
    end
    if isempty(refs), continue; end

    allOptional = true;
    for k = 1:numel(refs)
        [~, nm, ~] = fileparts(refs{k});
        if ~is_demo_file([nm '.m']) && ~is_path_loader_file(refs{k})
            allOptional = false;
            break;
        end
    end
    if allOptional && sum(keep) > 1
        keep(i) = false;
    end
end
paths = paths(keep);
end


function tf = is_path_loader_file(file)
% True if the file's entire body, aside from a handful of housekeeping
% lines, is devoted to computing a directory and calling addpath on it --
% a manually-invoked "load this optional extra" helper (e.g. addPIS.m),
% not a real library function that merely happens to touch the path.
% Conventionally-named setup scripts (startup*/setup*/...) are excluded
% even when short: their whole purpose is declaring the DEFAULT path for
% their surrounding directory, the opposite signal from an opt-in loader.
[~, nm, ~] = fileparts(file);
if is_setup_script([nm '.m'])
    tf = false;
    return;
end
txt = read_text_file(file);
lines = strsplit(txt, sprintf('\n'));
hasAddpath = false;
n = 0;
for k = 1:numel(lines)
    line = char(strtrim(lines{k}));
    if isempty(line) || startsWith(line, '%'), continue; end
    if ~isempty(strfind(line, 'addpath')), hasAddpath = true; end
    n = n + 1;
end
tf = hasAddpath && n <= 10;
end


% ======================================================================
% Name classifiers
% ======================================================================

function tf = is_skip_name(name)
% Directory names that should never be added to the path.
exact = { ...
    'doc', 'docs', 'documentation', 'man', 'guide', ...
    'html', 'website', ...
    'build', 'buildutils', 'bin', 'obj', 'dist', 'target', ...
    'node_modules', '__pycache__', ...
    'paper', ...
    'dev', 'devel', 'devtools', 'sandbox', 'scratch', 'maintenance', ...
    'bench', 'benchmarking', ...
    'python', 'julia', 'contrib', ...
    'extras', 'extensions', 'addons', 'media', ...
    '.git', '.github', '.svn', '.hg', '.circleci', '.vscode', '.idea'};
nlow = lower(name);
if any(strcmp(nlow, exact))
    tf = true; return;
end
% Hidden and underscore-prefixed dirs are never runtime path dirs.
if name(1) == '.' || name(1) == '_'
    tf = true; return;
end
prefixes = {'benchmark', 'sandbox'};
for k = 1:numel(prefixes)
    if startsWith(nlow, prefixes{k})
        tf = true; return;
    end
end
% A compound "<something>_help" name reads as maintainer/doc-generation
% tooling (e.g. FSDA's utilities_help), unlike a bare "help" folder, which
% is treated as tutorial-like content (see is_demoish_name).
if ~isempty(regexp(nlow, '_help$', 'once'))
    tf = true; return;
end
tf = false;
end


function tf = is_testish_name(name)
nlow = lower(name);
exact = {'test', 'tests', 'testing', 'unittest', 'unittests', ...
         'unit_test', 'unit_tests'};
if any(strcmp(nlow, exact))
    tf = true; return;
end
tf = ~isempty(regexp(nlow, '^(unit|perf|regression|reg)[-_]tests?$', 'once')) ...
     || ~isempty(regexp(nlow, '[-_]tests?$', 'once')) ...
     || ~isempty(regexp(nlow, '^tests?[-_]', 'once'));
end


function tf = is_demoish_name(name)
nlow = lower(name);
exact = {'example', 'examples', 'demo', 'demos', ...
         'tutorial', 'tutorials', 'apps', 'help'};
if any(strcmp(nlow, exact))
    tf = true; return;
end
tf = startsWith(nlow, 'example') || startsWith(nlow, 'demo') || ...
     startsWith(nlow, 'tutorial') || ...
     ~isempty(regexp(nlow, 'demos?$', 'once'));
end


function tf = is_vendored_dir(dirPath, name)
% A directory that is its own git checkout (submodule or nested clone), or
% a GitHub zip-drop (foo-master/), is a vendored third-party package.
nlow = lower(name);
if ~isempty(regexp(nlow, '[-_](master|main)$', 'once'))
    tf = true; return;
end
tf = exist(fullfile(dirPath, '.git'), 'file') ~= 0 || ...
     exist(fullfile(dirPath, '.git'), 'dir') ~= 0;
end


function tf = is_build_only_script(name)
% Return true if the filename looks like a build / install / dev
% script rather than a runtime library function. Note: Contents.m is
% treated as build-only since it contains only documentation comments.
[~, base, ~] = fileparts(name);
baseL = lower(base);
exact = {'buildfile', 'build', 'make', 'makefile', ...
         'install', 'setup', 'uninstall', ...
         'createmltbx', 'packagetoolbox', 'contents'};
if any(strcmp(baseL, exact))
    tf = true; return;
end
patterns = {'_dev$', '_install$', '_setup$', '_build$', ...
            '^install_', '^setup_', '^build_', ...
            '^compile', '^mex_compile', '^make_'};
for k = 1:numel(patterns)
    if ~isempty(regexp(baseL, patterns{k}, 'once'))
        tf = true; return;
    end
end
tf = false;
end


function tf = is_mex_ext(ext)
known = {'.mexa64', '.mexw32', '.mexw64', '.mexglx', '.mexmac', ...
         '.mexmaci', '.mexmaci64', '.mexmaca64', '.mexs64'};
tf = any(strcmpi(ext, known));
end


function tf = is_namespace_or_class(name)
% A directory name qualifies as a MATLAB namespace (+foo) or class
% folder (@foo) only if the part after the sigil is a legal MATLAB
% identifier.
if ~startsWith(name, '+') && ~startsWith(name, '@')
    tf = false; return;
end
inner = name(2:end);
tf = ~isempty(regexp(inner, '^[A-Za-z][A-Za-z0-9_]*$', 'once'));
end


function tf = is_platform_dir(name)
% Directories named after a build target / OS-arch that hold prebuilt
% binaries. Users pick one via a loader or copy its contents into
% `private/`; they do NOT addpath it.
nlow = lower(name);
exact = {'glnxa64', 'glnx86', 'maci', 'maci64', 'maca64', ...
         'pcwin', 'pcwin32', 'pcwin64', 'win32', 'win64', ...
         'sol2', 'mingw32', 'mingw64'};
if any(strcmp(nlow, exact))
    tf = true; return;
end
patterns = {'^darwin[-_]', '^linux[-_]', '^gnu-linux[-_]?', ...
            '^mac[-_]', '^macos[-_]', '^mingw[0-9]*[-_]', ...
            '^win[-_]', '^win32[-_]', '^win64[-_]', ...
            '^freebsd[-_]', '^cygwin[-_]'};
for k = 1:numel(patterns)
    if ~isempty(regexp(nlow, patterns{k}, 'once'))
        tf = true; return;
    end
end
tf = false;
end


function r = relpath(root, p)
if strcmp(root, p)
    r = '.';
    return;
end
r = p(numel(root)+1:end);
r = regexprep(r, '^[/\\]+', '');
r = strrep(r, '\', '/');
end
