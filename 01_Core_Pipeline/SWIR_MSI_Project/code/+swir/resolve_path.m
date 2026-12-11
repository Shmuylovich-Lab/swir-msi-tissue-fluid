function out = resolve_path(projectRoot,pathText)
%RESOLVE_PATH Resolve one declared root token or a project-relative path.
% Tokens are data, never executable expressions. Absolute paths pass through.
projectRoot=swir.project(projectRoot); pathText=string(pathText);
assert(isscalar(pathText),'swir:Path','Expected one path.');
if ismissing(pathText)||strlength(pathText)==0,out="";return;end
out=pathText;
if startsWith(out,"${")
    tok=regexp(char(out),'^\$\{([a-z_]+)\}[\\/]?(.*)$','tokens','once');
    if isempty(tok),error('swir:Path','Malformed path token: %s',out);end
    key=string(tok{1}); tail=string(tok{2});
    if key=="project_root"
        base=projectRoot;
    else
        P=swir.read_json(fullfile(projectRoot,'metadata','paths.json'));
        if ~isfield(P,key)||strlength(string(P.(key)))==0
            error('swir:MissingRoot','Configure metadata/paths.json root %s.',key);
        end
        base=string(P.(key));
    end
    out=fullfile(base,replace(tail,"\",filesep));
elseif ~startsWith(out,"/") && isempty(regexp(char(out),'^[A-Za-z]:[\\/]','once')) && ~startsWith(out,"\\")
    out=fullfile(projectRoot,out);
end
if contains(out,"${"),error('swir:Path','Nested/unresolved path token: %s',out);end
out=string(out);
end
