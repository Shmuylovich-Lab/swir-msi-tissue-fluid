function receipt=r06d_compat(frozen,current,root,register)
%R06D_COMPAT Append-only display extension. Original study/revisions remain frozen.
% This update adds one encoded+stretched annotation view and its review metadata.
    if nargin<4,register=false;end
    release=r06d_checkinstall();old=frozen.Protocol;
    stripped=current;stripped.CodeDigests=old.CodeDigests;
    assert(isequaln(stripped,old),'r06:ProtocolChanged', ...
        ['Frozen study settings differ. Keep StudyID, timepoint, geometry, display settings, and reader order unchanged. ' ...
         'ROI06d authorizes only the additional encoded SWIR annotation view.']);
    names=fieldnames(current.CodeDigests);
    assert(isequal(sort(names),sort(fieldnames(old.CodeDigests))), ...
        'r06d:UnsupportedCode','Unexpected frozen protocol code list.');
    known=release.SupportedBaseCodeSets;match=false;
    for j=1:numel(known)
        if isequaln(orderfields(old.CodeDigests),orderfields(known(j).Digests)),match=true;break;end
    end
    assert(match,'r06d:UnsupportedCode', ...
        'Unrecognized frozen software version. No existing annotation or study metadata was rewritten.');
    expected=release.CurrentBaseCodeDigests;
    assert(isequaln(orderfields(current.CodeDigests),orderfields(expected)), ...
        'r06d:MixedInstall','Current protocol functions are not the matching ROI06d release.');

    % ROI06d is an update on top of the region-enabled 06c workflow.
    cfile=fullfile(root,'annotation_extensions','ROI06c','extension_06c.mat');
    assert(exist(cfile,'file')==2,'r06d:Need06c', ...
        'ROI06c region extension is not registered. Restore the working 06c install and run upgrade_06_regions first.');
    cz=load(cfile,'Extension');
    assert(strcmp(cz.Extension.BaseProtocolDigest,frozen.ProtocolDigest), ...
        'r06d:Need06c','ROI06c extension belongs to a different frozen study.');

    p=fullfile(root,'annotation_extensions','ROI06d','extension_06d.mat');
    if exist(p,'file')==2
        z=load(p,'Extension');receipt=z.Extension;
        assert(strcmp(receipt.BaseProtocolDigest,frozen.ProtocolDigest)&& ...
            strcmp(receipt.ReleaseFingerprint,release.ReleaseFingerprint), ...
            'r06d:ReceiptMismatch','Encoded-view extension receipt does not match this study/release.');
        return
    end
    assert(register,'r06d:UpgradeRequired', ...
        'Saved work is intact. Close ROI06 GUI sessions and run upgrade_06_encoded_view once. Do not reset the study.');
    folder=fileparts(p);if exist(folder,'dir')~=7,mkdir(folder);end
    receipt=struct('ID','ROI06d_encoded_view_v1','CreatedUTC',r06_now(), ...
        'BaseProtocolDigest',frozen.ProtocolDigest,'BaseProtocolUnchanged',true, ...
        'ReleaseFingerprint',release.ReleaseFingerprint, ...
        'Description',['Add encoded + historically stretched SWIR RGB as a display-only annotation reference. ' ...
        'All wheal, buffer, exclusion and reference masks remain spatially identical across image constructions.']);
    guard=r06_lock(fullfile(folder,'extension_write.lock')); %#ok<NASGU>
    if exist(p,'file')~=2,r06_atomic(p,struct('Extension',receipt));end
end
