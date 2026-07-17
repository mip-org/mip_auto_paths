function results = evaluate_all(varargin)
%EVALUATE_ALL   Score auto_determine_paths against every training sample.
%
% Usage (from the auto_paths directory, under numbl):
%   numbl run harness/evaluate_all.m --path <mip> --path harness/shims --path .
%
% Optional argument: cell array of sample ids (e.g. {'manopt@8.0.0'}) to
% restrict the run. Default: all samples in manifest.json.
%
% For each sample:
%   - package root = cache/<id>/repo[/<subdirectory>]
%   - ground truth = mip.yaml (channel copy, or from the source tree when the
%     channel has none), paths + extra_paths expanded with
%     mip.build.compute_addpaths against that root
%   - prediction   = auto_determine_paths(root)
%   - paths under any recipe remove_dirs entry are masked from BOTH sides
%     (recipe info is used only for fair scoring, never given to the detector)
%   - compare as sets (order-insensitive), including extra group names
%
% Prints one line per sample plus diff details for failures, and a summary.

here = fileparts(mfilename('fullpath'));
base = fileparts(here);  % auto_paths/

manifest = jsondecode(fileread(fullfile(base, 'manifest.json')));

only = {};
if nargin >= 1 && ~isempty(varargin{1})
    only = varargin{1};
    if ischar(only), only = {only}; end
end

results = {};
nPass = 0; nFail = 0; nSkip = 0;

for i = 1:numel(manifest)
    s = manifest(i);
    if ~isempty(only) && ~any(strcmp(s.id, only))
        continue;
    end

    cacheDir = fullfile(base, 'cache', s.id);
    root = fullfile(cacheDir, 'repo');
    if has_value(s, 'subdirectory')
        root = fullfile(root, s.subdirectory);
    end
    if ~exist(fullfile(cacheDir, '.fetched'), 'file') || ~exist(root, 'dir')
        fprintf('SKIP  %s (not fetched)\n', s.id);
        nSkip = nSkip + 1;
        continue;
    end

    % --- ground truth
    if has_value(s, 'ground_truth_yaml')
        gtDir = fileparts(s.ground_truth_yaml);
    else
        gtDir = root;  % mip.yaml ships in the source repo
    end
    if ~exist(fullfile(gtDir, 'mip.yaml'), 'file')
        fprintf('SKIP  %s (no ground-truth mip.yaml yet)\n', s.id);
        nSkip = nSkip + 1;
        continue;
    end
    cfg = mip.config.read_mip_yaml(gtDir);
    gtPaths = mip.build.compute_addpaths(root, cfg.paths);
    gtExtra = struct();
    for g = fieldnames(cfg.extra_paths)'
        gtExtra.(g{1}) = mip.build.compute_addpaths(root, cfg.extra_paths.(g{1}));
    end

    % Ground-truth entries that don't exist in the raw source tree are
    % channel-overlay dirs (e.g. numbl shims): unpredictable from the
    % source alone, so out of scope.
    gtPaths = keep_existing(root, gtPaths);
    for g = fieldnames(gtExtra)'
        gtExtra.(g{1}) = keep_existing(root, gtExtra.(g{1}));
    end

    % --- prediction
    [predPaths, predExtra] = auto_determine_paths(root);

    % --- masking of recipe-removed dirs
    removed = {};
    if has_value(s, 'remove_dirs')
        removed = cellstr_list(s.remove_dirs);
    end
    gtPaths = mask_paths(gtPaths, removed);
    predPaths = mask_paths(predPaths, removed);
    for g = fieldnames(gtExtra)'
        gtExtra.(g{1}) = mask_paths(gtExtra.(g{1}), removed);
    end
    for g = fieldnames(predExtra)'
        predExtra.(g{1}) = mask_paths(predExtra.(g{1}), removed);
    end
    % A group emptied by masking no longer constrains the detector.
    gtExtra = drop_empty_groups(gtExtra);
    predExtra = drop_empty_groups(predExtra);

    % --- compare
    r = struct();
    r.id = s.id;
    r.pathsMissing = setdiff(gtPaths, predPaths);   % in GT, not predicted
    r.pathsSpurious = setdiff(predPaths, gtPaths);  % predicted, not in GT
    gtGroups = sort(fieldnames(gtExtra));
    predGroups = sort(fieldnames(predExtra));
    r.groupsMissing = setdiff(gtGroups, predGroups);
    r.groupsSpurious = setdiff(predGroups, gtGroups);
    r.groupDiffs = {};
    for g = intersect(gtGroups, predGroups)'
        gm = setdiff(gtExtra.(g{1}), predExtra.(g{1}));
        gs = setdiff(predExtra.(g{1}), gtExtra.(g{1}));
        if ~isempty(gm) || ~isempty(gs)
            r.groupDiffs{end+1} = struct('group', g{1}, ...
                'missing', {gm}, 'spurious', {gs});
        end
    end
    r.pass = isempty(r.pathsMissing) && isempty(r.pathsSpurious) && ...
             isempty(r.groupsMissing) && isempty(r.groupsSpurious) && ...
             isempty(r.groupDiffs);

    if r.pass
        fprintf('PASS  %s\n', s.id);
        nPass = nPass + 1;
    else
        fprintf('FAIL  %s\n', s.id);
        print_list('  paths missing', r.pathsMissing);
        print_list('  paths spurious', r.pathsSpurious);
        print_list('  groups missing', r.groupsMissing);
        print_list('  groups spurious', r.groupsSpurious);
        for k = 1:numel(r.groupDiffs)
            gd = r.groupDiffs{k};
            print_list(sprintf('  [%s] missing', gd.group), gd.missing);
            print_list(sprintf('  [%s] spurious', gd.group), gd.spurious);
        end
        nFail = nFail + 1;
    end
    results{end+1} = r;
end

fprintf('=== %d pass, %d fail, %d skipped\n', nPass, nFail, nSkip);
end


function tf = has_value(s, field)
tf = isfield(s, field) && ~isempty(s.(field)) && ...
     (~isnumeric(s.(field)) || ~all(isnan(s.(field))));
end


function paths = keep_existing(root, paths)
keep = true(1, numel(paths));
for i = 1:numel(paths)
    p = paths{i};
    if strcmp(p, '.'), continue; end
    keep(i) = exist(fullfile(root, p), 'dir') ~= 0;
end
paths = paths(keep);
end


function c = cellstr_list(v)
% jsondecode gives cell array of char for lists of strings; a single-element
% list may decode to a plain char row.
if ischar(v)
    c = {v};
elseif iscell(v)
    c = v;
else
    c = {};
end
end


function paths = mask_paths(paths, removed)
if isempty(removed) || isempty(paths)
    return;
end
keep = true(1, numel(paths));
for i = 1:numel(paths)
    p = strrep(paths{i}, '\', '/');
    for j = 1:numel(removed)
        r = strrep(removed{j}, '\', '/');
        if strcmp(p, r) || startsWith(p, [r '/'])
            keep(i) = false;
            break;
        end
    end
end
paths = paths(keep);
end


function s = drop_empty_groups(s)
for g = fieldnames(s)'
    if isempty(s.(g{1}))
        s = rmfield(s, g{1});
    end
end
end


function print_list(label, items)
if isempty(items), return; end
fprintf('%s: %s\n', label, strjoin(items, ', '));
end
