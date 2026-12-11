function p = project(p)
%PROJECT Absolute project root, independent of MATLAB's current directory.
if nargin==0 || strlength(string(p))==0
    p=fileparts(fileparts(fileparts(mfilename('fullpath'))));
end
p=string(char(java.io.File(char(p)).getCanonicalPath()));
if ~isfile(fullfile(p,'metadata','study_config.json'))
    error('swir:Project','Not a SWIR project: %s',p);
end
end
