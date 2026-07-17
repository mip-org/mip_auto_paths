function compare_agents(names)
%COMPARE_AGENTS   Compare agent-authored mip.yaml vs auto_determine_paths.
%
% For each name, expects:
%   agent_runs/<name>/src/       - the package source (no mip.yaml)
%   agent_runs/<name>/mip.yaml   - the agent's yaml
%   agent_runs/.gt/<name>/mip.yaml - channel ground truth (reference only)
%
% Prints, per package, the agent-vs-script diff (the training signal) and
% marks which side the channel ground truth agrees with.

here = fileparts(mfilename('fullpath'));
base = fileparts(here);
runsDir = fullfile(base, 'agent_runs');

for i = 1:numel(names)
    name = names{i};
    srcDir = fullfile(runsDir, name, 'src');
    fprintf('########## %s\n', name);

    agent = read_expanded(fullfile(runsDir, name), srcDir);
    auto = struct();
    [auto.paths, auto.extra] = auto_determine_paths(srcDir);
    gtDir = fullfile(runsDir, '.gt', name);
    gt = read_expanded(gtDir, srcDir);

    diff_side('paths', agent.paths, auto.paths, gt.paths);
    groups = union(fieldnames(agent.extra), fieldnames(auto.extra));
    groups = union(groups, fieldnames(gt.extra));
    for g = groups(:)'
        diff_side(['extra:' g{1}], ...
                  get_group(agent.extra, g{1}), ...
                  get_group(auto.extra, g{1}), ...
                  get_group(gt.extra, g{1}));
    end
end
end


function r = read_expanded(yamlDir, srcDir)
cfg = mip.config.read_mip_yaml(yamlDir);
r = struct();
r.paths = mip.build.compute_addpaths(srcDir, cfg.paths);
r.extra = struct();
for g = fieldnames(cfg.extra_paths)'
    r.extra.(g{1}) = mip.build.compute_addpaths(srcDir, cfg.extra_paths.(g{1}));
end
end


function v = get_group(s, g)
if isfield(s, g), v = s.(g); else, v = {}; end
end


function diff_side(label, agent, auto, gt)
agreed = isempty(setdiff(agent, auto)) && isempty(setdiff(auto, agent));
if agreed
    fprintf('  %-14s agent == script  (%s)\n', label, join_or_none(agent));
    gtSame = isempty(setdiff(gt, agent)) && isempty(setdiff(agent, gt));
    if ~gtSame
        fprintf('  %-14s   ... but channel GT differs: %s\n', '', ...
                join_or_none(gt));
    end
    return;
end
fprintf('  %-14s DISAGREE\n', label);
print_diff('agent only', setdiff(agent, auto), gt);
print_diff('script only', setdiff(auto, agent), gt);
end


function print_diff(side, items, gt)
for k = 1:numel(items)
    if any(strcmp(items{k}, gt))
        verdict = 'GT sides with this';
    else
        verdict = 'GT omits this';
    end
    fprintf('    [%s] %-30s (%s)\n', side, items{k}, verdict);
end
end


function s = join_or_none(c)
if isempty(c)
    s = '<none>';
else
    s = strjoin(c, ', ');
end
end
