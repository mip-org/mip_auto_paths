function tf = isvarname(s)
%ISVARNAME  Shim for numbl: true if s is a valid MATLAB identifier.
% Keyword check omitted; yaml mapping keys hitting keywords is not a
% realistic case for this harness.
tf = (ischar(s) || (isstring(s) && isscalar(s))) && ...
     ~isempty(regexp(char(s), '^[A-Za-z][A-Za-z0-9_]*$', 'once'));
end
