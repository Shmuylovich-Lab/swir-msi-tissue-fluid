function T=r06b_inventory(root,relativePaths)
%R06B_INVENTORY Exact file-byte audit. Used to prove originals were not rewritten.
    if nargin<2
        dd=dir(fullfile(root,'**','*'));dd=dd(~[dd.isdir]);
        relativePaths=cell(numel(dd),1);
        for j=1:numel(dd)
            p=fullfile(dd(j).folder,dd(j).name);relativePaths{j}=p(numel(root)+2:end);
        end
        relativePaths=sort(relativePaths);
    end
    p=string(relativePaths(:));hashes=strings(numel(p),1);exists=false(numel(p),1);
    for j=1:numel(p)
        f=fullfile(root,char(p(j)));exists(j)=exist(f,'file')==2;
        if exists(j),hashes(j)=string(r06b_filehash(f));end
    end
    T=table(p,exists,hashes,'VariableNames',{'RelativePath','Exists','SHA256'});
end
