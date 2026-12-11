function s=r06_now()
    d=datetime('now','TimeZone','UTC','Format','yyyy-MM-dd''T''HH:mm:ss.SSS''Z''');
    s=char(d);
end
