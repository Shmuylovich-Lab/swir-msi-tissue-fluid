function projectRoot = startup_swir(projectRoot)
%STARTUP_SWIR Add only the consolidated project paths, never legacy trees.
% Input: project folder; omitted => folder containing this function.
% Output: canonical absolute project folder. Requires MATLAB + Image
% Processing Toolbox and Statistics and Machine Learning Toolbox.
if nargin==0 || strlength(string(projectRoot))==0
    projectRoot = fileparts(mfilename('fullpath'));
end
projectRoot = string(char(java.io.File(char(projectRoot)).getCanonicalPath()));
addpath(char(projectRoot));
for folder=["code","code/vendor"]
    addpath(char(fullfile(projectRoot,folder)));
end
for folder=["code/figures","guis"]
    optionalPath=fullfile(projectRoot,folder);
    if isfolder(optionalPath)
        addpath(char(optionalPath));
    end
end
vendor=dir(fullfile(projectRoot,'code','vendor','*.m'));
active=erase(string({vendor.name}),'.m');
for name=active
    actual=string(which(char(name)));
    expected=fullfile(projectRoot,"code","vendor",name+".m");
    if actual~=expected
        error('swir:PathCollision','%s resolves to %s, expected %s.',name,actual,expected);
    end
end
required=["mat2gray","rgb2lab","filloutliers","stretchlim","imadjust", ...
    "drawpolygon","imwarp","tcdf","tinv","signrank","fitlm"];
missing=required(arrayfun(@(s) isempty(which(char(s))),required));
if ~isempty(missing)
    warning('swir:Dependencies','Required MATLAB functions unavailable: %s.',strjoin(missing,', '));
end
end
