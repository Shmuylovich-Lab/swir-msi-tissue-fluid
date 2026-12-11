function T=prepare_06_study(analysisRoot)
%PREPARE_06_STUDY Coordinator: freeze all reference displays before readers start.
% This does not load old ROIs or calculate any contrast result.
    if nargin<1,analysisRoot=fileparts(mfilename('fullpath'));end
    addpath(genpath(fullfile(analysisRoot,'helper_functions')));cfg=r06_config(analysisRoot);
    st=r06_store('study',cfg);rows={};
    for k=1:numel(st.SubjectNumbers)
        status="cached";message="";
        try,d=r06_loadcase(cfg,st,k);if ~d.HasPhoto,message="iPhone unavailable";end
        catch ME,status="failed";message=string(ME.message);end
        rows{end+1}=table(string(st.CaseCodes{k}),st.SubjectNumbers(k),status,message, ...
            'VariableNames',{'CaseCode','SubjectNumber','Status','Message'}); %#ok<AGROW>
    end
    T=vertcat(rows{:});p=fullfile(st.Root,['preparation_' r06_uid() '.csv']);writetable(T,p);
    disp(T);fprintf('Preparation audit: %s\n',p);
end
