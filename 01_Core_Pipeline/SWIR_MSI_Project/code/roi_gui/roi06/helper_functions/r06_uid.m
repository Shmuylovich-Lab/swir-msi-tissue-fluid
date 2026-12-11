function s=r06_uid()
%R06_UID Unique append-only revision/export identifier; not a participant ID.
    s=char(java.util.UUID.randomUUID());s=strrep(s,'-','');
end
