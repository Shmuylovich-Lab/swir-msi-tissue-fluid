function varargout=r06_geom(action,varargin)
%R06_GEOM Pure geometry; never consumes optical intensities or contrast results.
% Rasterization uses saved XY polygons on the original grid. The stored XY is
% authoritative for both ellipses and polygons; no silent refit of edited buffers.
    switch action
        case 'empty'
            varargout{1}=struct('Type','none','XY',zeros(0,2),'Center',[NaN NaN], ...
                'SemiAxes',[NaN NaN],'RotationAngle',NaN);
        case 'ellipse'
            c=double(varargin{1});a=double(varargin{2});theta=double(varargin{3});
            assert(numel(c)==2&&numel(a)==2&&all(a>0)&&all(isfinite([c a theta])), ...
                'r06:Ellipse','Invalid ellipse parameters.');
            t=(0:719)'*(2*pi/720);R=[cosd(theta) -sind(theta);sind(theta) cosd(theta)];
            xy=[a(1)*cos(t),a(2)*sin(t)]*R'+c;
            sh=r06_geom('empty');sh.Type='ellipse';sh.XY=xy;sh.Center=c;
            sh.SemiAxes=a;sh.RotationAngle=mod(theta,360);varargout{1}=sh;
        case 'polygon'
            xy=double(varargin{1});checkPolygon(xy);
            sh=r06_geom('empty');sh.Type='polygon';sh.XY=xy;varargout{1}=sh;
        case 'fromroi'
            h=varargin{1};sh=r06_geom('empty');
            if isa(h,'images.roi.Ellipse')
                sh.Type='ellipse';sh.XY=double(h.Vertices);sh.Center=double(h.Center);
                sh.SemiAxes=double(h.SemiAxes);sh.RotationAngle=double(h.RotationAngle);
            elseif isa(h,'images.roi.Polygon')
                sh.Type='polygon';sh.XY=double(h.Position);checkPolygon(sh.XY);
            else,error('r06:ROIType','Only ellipse or polygon ROI is supported.');end
            assert(size(sh.XY,1)>=3&&all(isfinite(sh.XY(:))),'r06:EmptyDrawing','Drawing is empty.');
            varargout{1}=sh;
        case 'mask'
            sh=varargin{1};sz=varargin{2};pad=0;if numel(varargin)>2,pad=varargin{3};end
            M=false(sz+2*pad);
            if ~strcmp(sh.Type,'none')&&~isempty(sh.XY)
                M=poly2mask(sh.XY(:,1)+pad,sh.XY(:,2)+pad,sz(1)+2*pad,sz(2)+2*pad);
            end
            varargout{1}=M;
        case 'autobuffer'
            sh=varargin{1};sz=varargin{2};cfg=varargin{3};
            E=r06_geom('mask',sh,sz);[y,x]=find(E);
            assert(numel(x)>=3,'r06:WhealEmpty','Draw the full wheal first.');
            c=[mean(x),mean(y)];z=[x-c(1),y-c(2)];S=z'*z/numel(x)+eye(2)/12;
            [U,D]=eig((S+S')/2);[d,ix]=sort(diag(D),'descend');U=U(:,ix);
            if det(U)<0,U(:,2)=-U(:,2);end
            a=2*sqrt(max(d(:)',eps));k=1;
            % Include complete pixel footprints AND any off-frame drawn boundary.
            for dx=[-.5 .5]
                for dy=[-.5 .5]
                    v=([x+dx,y+dy]-c)*U;k=max(k,max(sqrt(sum((v./a).^2,2))));
                end
            end
            v=(sh.XY-c)*U;k=max(k,max(sqrt(sum((v./a).^2,2))));
            r=sqrt(nnz(E)/pi);a=a*k+cfg.BufferMarginFraction*r;
            out=r06_geom('ellipse',c,a,atan2d(U(2,1),U(1,1)));
            % Increase conservatively if polygon approximation lost a corner.
            for j=1:3
                M=r06_geom('mask',out,sz);
                if all(M(E)),break;end
                out=r06_geom('ellipse',c,out.SemiAxes+0.5,out.RotationAngle);
            end
            varargout{1}=out;
        case 'evaluate'
            rec=varargin{1};data=varargin{2};cfg=varargin{3};
            [M,Q]=evaluate(rec,data,cfg);varargout={M,Q};
        case 'policies'
            rec=varargin{1};data=varargin{2};cfg=varargin{3};
            [M,Q]=evaluate(rec,data,cfg);
            assert(~strcmp(rec.Wheal.Type,'none')&&~strcmp(rec.Buffer.Type,'none'), ...
                'r06:Incomplete','Wheal and buffer must be defined.');
            [V,G]=policies(rec,data,cfg,M,Q);varargout={V,G};
        otherwise,error('r06:GeometryAction','Unknown geometry action: %s',action);
    end
end

function [M,Q]=evaluate(rec,data,cfg)
    sz=data.ImageSize;S=logical(data.Support);
    E=r06_geom('mask',rec.Wheal,sz);A=r06_geom('mask',rec.AutoBuffer,sz);
    Bf=r06_geom('mask',rec.Buffer,sz);
    blood=false(sz);artifact=false(sz);invalid=false(sz);
    for k=1:numel(rec.Exclusions)
        ex=rec.Exclusions(k);m=r06_geom('mask',ex.Shape,sz);
        switch ex.Category
            case 'blood',blood=blood|m;
            case 'foreign_object',artifact=artifact|m;
            case 'acquisition_invalid',invalid=invalid|m;
            otherwise,error('r06:ExclusionType','Unknown exclusion type.');
        end
    end
    valid=S&~invalid;ex=blood|artifact;L=E&valid&~ex;
    M=struct('WhealMask',E,'LesionMask',L,'AutoBufferMask',A,'BufferMask',Bf, ...
        'BloodMask',blood,'ArtifactMask',artifact,'AcquisitionInvalidMask',invalid, ...
        'ExclusionMask',ex,'ValidMask',valid,'NominalBackgroundMask',false(sz));
    errors={};warnings={};retention=NaN;minInside=true;
    if strcmp(rec.Wheal.Type,'none'),errors{end+1}='Full wheal has not been drawn';end
    if nnz(L)<cfg.MinLesionPixels,errors{end+1}='Too few measured lesion pixels';end
    if ~any(Bf(:)),errors{end+1}='Buffer has not been generated';end
    r=sqrt(nnz(E)/pi);touches=any(E(1,:))||any(E(end,:))||any(E(:,1))||any(E(:,end));
    if ~strcmp(rec.Buffer.Type,'none')&&any(E(:))
        pad=canvasPad(rec,sz,r,cfg);
        ep=r06_geom('mask',rec.Wheal,sz,pad);up=r06_geom('mask',rec.Buffer,sz,pad);
        ap=r06_geom('mask',rec.AutoBuffer,sz,pad);
        if any(ep(:)&~up(:)),errors{end+1}='Buffer does not contain the full wheal';end
        minInside=~any(ap(:)&~up(:));
        if cfg.RequireAutoBufferContainment&&~minInside
            errors{end+1}='Edited buffer is smaller than the automatic minimum in at least one direction';
        end
        d=double(bwdist(up));plan=d>cfg.NominalExtraGap*r & d<=(cfg.NominalExtraGap+cfg.NominalWidth)*r;
        iy=pad+(1:sz(1));ix=pad+(1:sz(2));
        M.NominalBackgroundMask=plan(iy,ix)&valid&~ex&~Bf&~E;
        retention=nnz(M.NominalBackgroundMask)/max(nnz(plan),1);
        outsideXY=rec.Wheal.XY(:,1)<0.5|rec.Wheal.XY(:,1)>sz(2)+.5| ...
            rec.Wheal.XY(:,2)<.5|rec.Wheal.XY(:,2)>sz(1)+.5;
        touches=touches||any(outsideXY);
    end
    if touches
        warnings{end+1}='Wheal reaches image edge; its full extent may be unobserved';
        if ~rec.ExtentTruncated,errors{end+1}='Acknowledge uncertain/truncated extent at the image edge';end
    end
    if isfinite(retention)&&(retention<cfg.MinRetainedFraction|| ...
            nnz(M.NominalBackgroundMask)<cfg.MinBackgroundPixels|| ...
            nnz(M.NominalBackgroundMask)<cfg.MinBackgroundToLesionRatio*nnz(L))
        warnings{end+1}='Nominal background has inadequate coverage; do not move it to rescue the result';
        if ~rec.CoverageAcknowledged,errors{end+1}='Acknowledge limited background coverage';end
    end
    if ~rec.BufferReviewed,errors{end+1}='Review the buffer';end
    if ~rec.BloodReviewComplete,errors{end+1}='Complete the blood/artifact review';end
    if ~rec.ViewsReviewed,errors{end+1}='Confirm review of all available reference views';end
    if strcmp(rec.Confidence,'Not rated'),errors{end+1}='Rate boundary confidence';end
    if strcmp(rec.BufferMode,'manual')&&isempty(strtrim(rec.BufferReason))
        errors{end+1}='Record why the buffer was edited';
    end
    if (rec.ExtentTruncated||strcmp(rec.Confidence,'Low'))&&isempty(strtrim(rec.Notes))
        errors{end+1}='Explain the low-confidence/uncertain boundary';
    end
    for k=1:numel(rec.Exclusions)
        if isempty(strtrim(rec.Exclusions(k).Reason)),errors{end+1}='An exclusion lacks a reason';end
    end
    Q=struct('Errors',{unique(errors,'stable')},'Warnings',{warnings}, ...
        'EquivalentRadiusPixels',r,'WhealPixels',nnz(E),'MeasuredLesionPixels',nnz(L), ...
        'NominalBackgroundPixels',nnz(M.NominalBackgroundMask), ...
        'NominalRetainedFraction',retention,'BufferContainsAutomaticMinimum',minInside, ...
        'WhealTouchesImageEdge',touches,'LesionRetainedFraction',nnz(L)/max(nnz(E),1));
end

function [V,G]=policies(rec,data,cfg,M,Q)
    sz=data.ImageSize;r=Q.EquivalentRadiusPixels;pad=canvasPad(rec,sz,r,cfg);
    up=r06_geom('mask',rec.Buffer,sz,pad);d=double(bwdist(up));
    [ey,ex]=find(M.WhealMask);c=[mean(ex),mean(ey)];
    [x,y]=meshgrid((1:sz(2)+2*pad)-pad,(1:sz(1)+2*pad)-pad);
    theta=mod(atan2d(y-c(2),x-c(1)),360);iy=pad+(1:sz(1));ix=pad+(1:sz(2));
    V=struct([]);
    for gap=cfg.GapFractions
        for width=cfg.WidthFractions
            plan=d>gap*r & d<=(gap+width)*r;
            add(sprintf('BUF_G%02d_W%02d',round(100*gap),round(100*width)), ...
                'full_ring',gap,width,NaN,plan);
        end
    end
    nominal=d>cfg.NominalExtraGap*r & d<=(cfg.NominalExtraGap+cfg.NominalWidth)*r;
    for angle=cfg.HalfCentersDeg
        ang=abs(mod(theta-angle+180,360)-180);
        add(sprintf('HALF_%03d',angle),'half_ring',cfg.NominalExtraGap,cfg.NominalWidth,angle, ...
            nominal & ang<90);
    end
    G=struct('PadPixels',pad,'NominalPlanPadded',nominal,'EquivalentRadiusPixels',r, ...
        'BufferMask',M.BufferMask,'AutoBufferMask',M.AutoBufferMask,'WhealMask',M.WhealMask, ...
        'GeometryRule','Euclidean distance outside exact approved buffered exclusion');
    function add(id,family,gap,width,angle,plan)
        in=plan(iy,ix);B=in&M.ValidMask&~M.ExclusionMask&~M.WhealMask&~M.BufferMask;
        nb=nnz(B);np=nnz(plan);ratio=nb/max(np,1);issues={};
        if ratio<cfg.MinRetainedFraction,issues{end+1}='insufficient background coverage';end
        if nb<cfg.MinBackgroundPixels,issues{end+1}='too few background pixels';end
        if nb<cfg.MinBackgroundToLesionRatio*nnz(M.LesionMask),issues{end+1}='background/lesion area below minimum';end
        if nnz(M.LesionMask)<cfg.MinLesionPixels,issues{end+1}='too few lesion pixels';end
        [yy,xx]=find(B);offset=NaN;
        if ~isempty(xx),[ly,lx]=find(M.LesionMask);offset=norm([mean(xx)-mean(lx),mean(yy)-mean(ly)])/r;end
        v=struct('ID',string(id),'Family',string(family),'LesionMask',M.LesionMask, ...
            'BackgroundMask',B,'Valid',isempty(issues),'Status',string(strjoin(issues,'; ')), ...
            'GapFraction',gap,'WidthFraction',width,'AngleDeg',angle, ...
            'LesionPixels',nnz(M.LesionMask),'BackgroundPixels',nb,'IntendedBackgroundPixels',np, ...
            'RetainedFraction',ratio,'LostToCrop',np-nnz(in),'LostWithinFrame',nnz(in)-nb, ...
            'CentroidOffsetOverRadius',offset);
        if isempty(V),V=v;else,V(end+1)=v;end
        assert(~any(B(:)&(M.BufferMask(:)|M.LesionMask(:))),'Background enters buffer.');
    end
end

function pad=canvasPad(rec,sz,r,cfg)
    xy=[rec.Wheal.XY;rec.AutoBuffer.XY;rec.Buffer.XY];
    assert(all(isfinite(xy(:))),'r06:Coordinates','Nonfinite drawing coordinates.');
    lim=cfg.MaxCoordinateMarginFactor;
    assert(all(xy(:,1)>=-lim*sz(2)&xy(:,1)<=(1+lim)*sz(2)& ...
        xy(:,2)>=-lim*sz(1)&xy(:,2)<=(1+lim)*sz(1)), ...
        'r06:Coordinates','Drawing extends implausibly far outside the image.');
    spill=max([0;.5-xy(:,1);xy(:,1)-sz(2)-.5;.5-xy(:,2);xy(:,2)-sz(1)-.5]);
    pad=ceil(spill+(max(cfg.GapFractions)+max(cfg.WidthFractions))*r+5);
    assert(prod(sz+2*pad)<=cfg.MaxCanvasPixels,'r06:Canvas','Drawing needs too large a padded canvas.');
end
function checkPolygon(xy)
    assert(size(xy,2)==2&&size(xy,1)>=3&&all(isfinite(xy(:))), ...
        'r06:Polygon','Polygon needs at least three finite vertices.');
    if isequal(xy(1,:),xy(end,:)),xy=xy(1:end-1,:);end
    assert(size(unique(xy,'rows'),1)==size(xy,1),'r06:Polygon','Remove duplicate polygon vertices.');
    assert(polyarea(xy(:,1),xy(:,2))>1,'r06:Polygon','Polygon area is too small.');
    % Reject proper self-intersections; no automatic polyshape repair is used.
    n=size(xy,1);
    for i=1:n
        a=xy(i,:);b=xy(mod(i,n)+1,:);
        for j=i+1:n
            if j==i+1||(i==1&&j==n),continue;end
            c=xy(j,:);d=xy(mod(j,n)+1,:);
            o1=cross2(b-a,c-a);o2=cross2(b-a,d-a);o3=cross2(d-c,a-c);o4=cross2(d-c,b-c);
            proper=(o1*o2<0&&o3*o4<0);
            touching=(abs(o1)<1e-9&&onSegment(a,b,c))||(abs(o2)<1e-9&&onSegment(a,b,d))|| ...
                (abs(o3)<1e-9&&onSegment(c,d,a))||(abs(o4)<1e-9&&onSegment(c,d,b));
            assert(~(proper||touching),'r06:Polygon','Polygon crosses or touches itself; edit its vertices.');
        end
    end
end
function z=cross2(a,b),z=a(1)*b(2)-a(2)*b(1);end

function tf=onSegment(a,b,p)
    tf=all(p>=min(a,b)-1e-9 & p<=max(a,b)+1e-9);
end
