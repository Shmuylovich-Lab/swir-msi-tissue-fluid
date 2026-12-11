function results = run_project_checks(projectRoot)
%RUN_PROJECT_CHECKS Run meaningful MATLAB fixture checks of active code.
% These are execution tests, not a claim that the cohort has been rerun.
projectRoot=startup_swir(projectRoot);
results=runtests(fullfile(projectRoot,'tests'),'IncludeSubfolders',true);
disp(results);assertSuccess(results);
end
