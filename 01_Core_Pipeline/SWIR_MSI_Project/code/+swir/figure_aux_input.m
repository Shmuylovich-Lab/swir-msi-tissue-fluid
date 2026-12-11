function [path,row] = figure_aux_input(X,inputID)
%FIGURE_AUX_INPUT Resolve an explicitly declared, checksum-pinned auxiliary file.
% Auxiliary bench/video/colorimetry data are independent of cohort image input.
p=fullfile(X.Run.LockedRoot,'auxiliary_inputs.csv');
assert(isfile(p),'swir:FigureAuxMetadata','Lock auxiliary_inputs.csv with the run before auxiliary figures.');
swir.figure_verify_source(X,p);
M=swir.read_table(p);swir.figure_require(M,["InputID","Path","SHA256","Schema"],p);
k=find(M.InputID==string(inputID));
assert(isscalar(k),'swir:FigureAuxMetadata','Declare exactly one auxiliary input %s.',inputID);
row=M(k,:);
assert(~ismissing(row.Path)&&strlength(row.Path)>0,'swir:FigureAuxMissing', ...
    'Set metadata/auxiliary_inputs.csv Path and SHA256 for %s (%s), then create/lock a new run.',inputID,row.Schema);
path=swir.resolve_path(X.Run.ProjectRoot,row.Path);
assert(isfile(path),'swir:FigureAuxMissing','Auxiliary input %s is missing: %s.',inputID,path);
assert(~ismissing(row.SHA256)&&strlength(row.SHA256)==64,'swir:FigureAuxHash', ...
    'Pin a SHA256 for auxiliary input %s before locking this run.',inputID);
assert(strcmpi(swir.hash_file(path),row.SHA256),'swir:FigureAuxHash','Auxiliary input hash mismatch: %s.',path);
end
