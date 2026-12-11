function release=r06c_checkinstall()
%R06C_CHECKINSTALL Preserve ROI06c region tools under the current ROI06d install.
    r06d_checkinstall();
    p=fullfile(fileparts(fileparts(mfilename('fullpath'))),'release_06c.json');
    release=jsondecode(fileread(p));
end
