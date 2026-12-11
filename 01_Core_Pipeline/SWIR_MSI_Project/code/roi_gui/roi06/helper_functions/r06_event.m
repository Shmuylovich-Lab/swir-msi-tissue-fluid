function rec=r06_event(rec,action,details)
    e=struct('UTC',r06_now(),'Action',char(action),'Details',char(details));
    rec.Events(end+1)=e;
end
