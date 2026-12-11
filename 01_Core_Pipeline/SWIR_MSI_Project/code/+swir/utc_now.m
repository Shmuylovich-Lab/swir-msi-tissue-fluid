function s = utc_now()
%UTC_NOW ISO-8601 timestamp for provenance.
s=string(datetime('now','TimeZone','UTC','Format',"yyyy-MM-dd'T'HH:mm:ss.SSS'Z'"));
end
