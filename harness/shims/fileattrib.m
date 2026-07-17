function [status, info] = fileattrib(p)
%FILEATTRIB  Shim for numbl covering mip.paths.get_absolute_path's usage:
% status is whether the path exists, info.Name is the absolute path with
% '.' and '..' segments resolved lexically (symlinks not resolved).
p = char(p);
status = exist(p, 'file') ~= 0 || exist(p, 'dir') ~= 0;
if ~startsWith(p, '/')
    p = fullfile(pwd, p);
end
parts = strsplit(p, '/');
out = {};
for k = 1:numel(parts)
    seg = parts{k};
    if isempty(seg) || strcmp(seg, '.')
        continue;
    elseif strcmp(seg, '..')
        if ~isempty(out), out(end) = []; end
    else
        out{end+1} = seg; %#ok<AGROW>
    end
end
info = struct('Name', ['/' strjoin(out, '/')]);
end
