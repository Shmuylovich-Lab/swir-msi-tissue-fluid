function save_run(Run)
%SAVE_RUN Persist working run status. Locked result tables are never modified.
p=fullfile(Run.ProcessedRoot,'run.mat');tmp=string(tempname(Run.ProcessedRoot))+".mat";
save(tmp,'Run','-v7.3');[ok,msg]=movefile(tmp,p,'f');
if ~ok,error('swir:Write','%s',msg);end
swir.write_json(fullfile(Run.ProcessedRoot,'run_status.json'),Run);
end
