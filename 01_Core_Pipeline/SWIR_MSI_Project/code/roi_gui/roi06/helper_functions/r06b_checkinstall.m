function release=r06b_checkinstall()
%R06B_CHECKINSTALL Preserve ROI06b display recipe under the current ROI06d install.
    r06d_checkinstall();
    p=fullfile(fileparts(fileparts(mfilename('fullpath'))),'release_06b.json');
    release=jsondecode(fileread(p));
end
