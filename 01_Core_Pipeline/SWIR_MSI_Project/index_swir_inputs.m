function [A,Report] = index_swir_inputs(projectRoot,varargin)
%INDEX_SWIR_INPUTS Discover acquisition paths with the version 2 scanner.
%   [A,R] = index_swir_inputs(projectRoot)
%   ...,'Write',false          reports only; preserve acquisitions.csv
%   ...,'InspectArrays',true   inspect selected MAT variables and image grids
%   ...,'Subjects',"subj_07"   scan one existing subject selection
%
% Set DatasetRoot with configure_swir first. Existing explicit identities
% and valid custom image selections are retained. Every metadata write has
% a dated backup. Original image arrays are read-only.
projectRoot=startup_swir(projectRoot);
[A,Report]=scan_swir_dataset_v2(projectRoot,"",varargin{:});
end
