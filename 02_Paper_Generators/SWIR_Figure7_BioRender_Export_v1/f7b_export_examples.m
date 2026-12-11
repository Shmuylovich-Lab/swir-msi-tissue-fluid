function [Files,Audit,Sources] = f7b_export_examples(X,outDir,varargin)
%F7B_EXPORT_EXAMPLES Eight current-run Figure 7A images and scored ROI outlines.
% The v2.7 policy stores identical native-grid ROIs and reviewed common
% support for PRE and five_min. Use these exact saved masks. No additional
% registration, ROI transfer, exclusion editing, normalization or stretch.
% Presentation order per participant: Photo PRE, Photo 5 min, SWIR PRE,
% SWIR 5 min. Participants are sorted by their locked ITA values.
%
% CropBoxes: [] for the legacy context crop expanded to include ALL scored
% outlines, or 2-by-4 inclusive [x1 y1 x2 y2] in displayed subject order.
% Resolution controls outlined PNGs/montages; clean PNGs keep native pixels.

ip=inputParser;
addParameter(ip,'CropBoxes',[],@(v)isnumeric(v)&&(isempty(v)||isequal(size(v),[2 4])));
addParameter(ip,'ContextFactor',2.5,@(v)isnumeric(v)&&isscalar(v)&&isfinite(v)&&v>=1);
addParameter(ip,'Resolution',600,@(v)isnumeric(v)&&isscalar(v)&&v==fix(v)&&v>=150&&v<=2400);
parse(ip,varargin{:});o=ip.Results;
outDir=string(outDir);
assert(~isfolder(outDir),'swir:F7AExists','Use a new output directory.');
subjects=swir.figure_examples(X,2);meta=swir.figure_subjects(X);
assert(isequal(sort(subjects(:)),["subj_08";"subj_19"]), ...
    'swir:F7AExamples','The verified Figure 7 examples are subj_08 and subj_19.');
[yes,k]=ismember(subjects,meta.Subject);assert(all(yes),'swir:F7ASubject','Missing example metadata.');
[ita,order]=sort(meta.ITA(k));subjects=subjects(order);
reader=string(X.Run.Config.PrimaryReader);
assert(reader=="reader01",'swir:F7AReader','These examples use the primary Reader 1 ROIs.');
times=["pre","five_min","pre","five_min"];
conditions=["iPhone_RGB","iPhone_RGB","Encoded_SWIR_historicalStretch","Encoded_SWIR_historicalStretch"];
tags=["Photo_Before","Photo_5min","SWIR_Before","SWIR_5min"];
% Prepare/validate everything before writing any images.
TilesRGB=cell(2,4);LesionMasks=cell(2,1);BackgroundMasks=cell(2,1);Supports=cell(2,1);
records=cell(8,1);crops=zeros(2,4);sourcePaths=strings(0,1);sourceHashes=strings(0,1);
for s=1:2
    subject=subjects(s);
    fprintf('Figure 7A | %s | reading saved images and reviewed paired masks...\n',subject);
    [~,P0,z0]=swir.figure_image(X,subject,'pre','iPhone_RGB');
    [~,P5,z5]=swir.figure_image(X,subject,'five_min','iPhone_RGB');
    [Pair,zp]=swir.figure_pair(X,subject,reader);
    [Lnom,Bnom,Q,zq]=swir.figure_roi(X,subject,reader);
    for pp={P0,P5}
        P=pp{1};
        assert(isfield(P,'RunID')&&string(P.RunID)==string(X.Run.ID), ...
            'swir:F7AImageRun','Example image belongs to a different run.');
    end
    assert(P0.AcquisitionIndex==1&&P5.AcquisitionIndex==6, ...
        'swir:F7AAcquisition','Expected pre (1) and five_min (6) acquisitions.');
    required={'PreVariant','PostVariant','PreSupport','PostSupport','SupportPolicy', ...
        'PreSourceHash','PostSourceHash','PreImageNames','PostImageNames', ...
        'PreImageFingerprints','PostImageFingerprints','CoverageReferenceReader', ...
        'CurrentReaderRevisionID','ReviewID','ReviewHash'};
    assert(all(isfield(Pair,required)),'swir:F7APairSchema','Missing v2.7 paired-mask provenance.');
    assert(string(Pair.SupportPolicy)=="reader01_common_coverage_v27"&& ...
        string(Pair.CoverageReferenceReader)==reader&& ...
        string(Pair.CurrentReaderRevisionID)==string(Q.RevisionID)&& ...
        strlength(string(Pair.ReviewID))>0&&strlength(string(Pair.ReviewHash))>0, ...
        'swir:F7ACoverage','The examples require the corrected Reader 1 coverage policy.');
    assert(string(Pair.PreSourceHash)==string(P0.SourceHash)&& ...
        string(Pair.PostSourceHash)==string(P5.SourceHash), ...
        'swir:F7ASource','Image acquisition hashes differ from the scored pair.');
    allowed=Pair.PreSupport;
    assert(islogical(allowed)&&ismatrix(allowed)&&any(allowed(:))&& ...
        isequal(allowed,Pair.PostSupport)&& ...
        isequal(size(allowed),size(P0.Support),size(P5.Support))&& ...
        ~any(allowed(:)&~logical(P0.Support(:)))&& ...
        ~any(allowed(:)&~logical(P5.Support(:))), ...
        'swir:F7ASupport','Saved v2.7 common coverage does not match the two image grids.');
    assert(isequal(Pair.PreVariant.LesionMask,Lnom)&& ...
        isequal(Pair.PostVariant.LesionMask,Lnom)&& ...
        isequal(Pair.PreVariant.BackgroundMask,Bnom)&& ...
        isequal(Pair.PostVariant.BackgroundMask,Bnom), ...
        'swir:F7AGeometry','Saved paired ROI geometry differs from the accepted Reader 1 ROIs.');
    L=Lnom&allowed;B=Bnom&allowed;
    assert(any(L(:))&&any(B(:))&&~any(L(:)&B(:)), ...
        'swir:F7AMasks','Scored lesion/background masks are empty or overlap.');
    countFields={'PreLesionPixels','PreBackgroundPixels','PairedPostLesionPixels','PairedPostBackgroundPixels'};
    assert(all(isfield(Pair,countFields))&& ...
        isequal(double([Pair.PreLesionPixels Pair.PreBackgroundPixels ...
        Pair.PairedPostLesionPixels Pair.PairedPostBackgroundPixels]), ...
        double([nnz(L) nnz(B) nnz(L) nnz(B)])), ...
        'swir:F7ACounts','Outline masks differ from the scored paired-region counts.');
    if isempty(o.CropBoxes)
        crop=legacyCrop(L,L|B,o.ContextFactor);
    else
        crop=validateCrop(o.CropBoxes(s,:),size(allowed));
    end
    yy=crop(2):crop(4);xx=crop(1):crop(3);
    lc=L(yy,xx);bc=B(yy,xx);
    assert(nnz(lc)==nnz(L)&&nnz(bc)==nnz(B),'swir:F7ACrop', ...
        'The display crop would truncate a scored ROI for %s.',subject);
    crops(s,:)=crop;Supports{s}=allowed(yy,xx);LesionMasks{s}=lc;BackgroundMasks{s}=bc;
    for j=1:4
        if times(j)=="pre"
            P=P0;z=z0;pairNames=string(Pair.PreImageNames);pairHashes=string(Pair.PreImageFingerprints);
        else
            P=P5;z=z5;pairNames=string(Pair.PostImageNames);pairHashes=string(Pair.PostImageFingerprints);
        end
        imageIndex=find(string({P.Images.Name})==conditions(j));
        pairIndex=find(pairNames==conditions(j));
        assert(isscalar(imageIndex)&&isscalar(pairIndex),'swir:F7ACondition','Missing/duplicate example condition.');
        rgb=P.Images(imageIndex).RGB;fingerprint=swir.hash_array(rgb);
        assert(isa(rgb,'double')&&isreal(rgb)&&ndims(rgb)==3&&size(rgb,3)==3&& ...
            isequal([size(rgb,1) size(rgb,2)],size(allowed))&&all(isfinite(rgb(:)))&& ...
            all(rgb(:)>=0&rgb(:)<=1)&&fingerprint==string(P.Images(imageIndex).Fingerprint)&& ...
            fingerprint==pairHashes(pairIndex), ...
            'swir:F7AImage','Saved RGB pixels/fingerprint do not match the scored paired image.');
        TilesRGB{s,j}=rgb(yy,xx,:);
        n=(s-1)*4+j;
        records{n}=table(n,subject,ita(s),times(j),conditions(j), ...
            string(P.AcquisitionID),double(P.AcquisitionIndex),string(z.Path),string(z.SHA256), ...
            string(P.SourceHash),fingerprint,swir.hash_array(TilesRGB{s,j}), ...
            string(Q.RevisionID),string(Pair.ReviewID),string(Pair.ReviewHash), ...
            string(zp.Path),string(zp.SHA256),string(Pair.SupportPolicy), ...
            crop(1),crop(2),crop(3),crop(4),nnz(lc),nnz(bc),nnz(Supports{s}), ...
            'VariableNames',{'Order','Subject','ITA','Timepoint','ConditionName', ...
            'AcquisitionID','AcquisitionIndex','SourceMAT','SourceMAT_SHA256', ...
            'SourceHash','FullRGBFingerprint','CroppedRGBFingerprint','ROIRevisionID', ...
            'ReviewID','ReviewHash','PairMAT','PairMAT_SHA256','SupportPolicy', ...
            'CropX1','CropY1','CropX2','CropY2','LesionPixels','BackgroundPixels','SupportedPixels'});
    end
    for z={z0,z5,zp,zq}
        a=z{1};sourcePaths(end+1,1)=string(a.Path);sourceHashes(end+1,1)=string(a.SHA256); %#ok<AGROW>
    end
end
Audit=vertcat(records{:});Sources=table(sourcePaths,sourceHashes,'VariableNames',{'Path','SHA256'});
mkdir(outDir);clean=fullfile(outDir,'Tiles_Clean_PNG8');mkdir(clean);
roi=fullfile(outDir,'Tiles_With_ROI');mkdir(roi);
numeric=fullfile(outDir,'source_data');mkdir(numeric);
Files=struct('CleanFolder',string(clean),'ROIFolder',string(roi),'OutputFolder',string(outDir));
pngClean=strings(8,1);pngROI=pngClean;pdfROI=pngClean;cleanHash=pngClean;roiHash=pngClean;
for s=1:2
    for j=1:4
        n=(s-1)*4+j;stem=sprintf('%02d_%s_%s',n,subjects(s),tags(j));
        pngClean(n)=fullfile(clean,stem+".png");pngROI(n)=fullfile(roi,stem+".png");pdfROI(n)=fullfile(roi,stem+".pdf");
        rgb=TilesRGB{s,j};support=Supports{s};Q8=uint8(round(255*rgb));
        if all(support(:)),imwrite(Q8,pngClean(n));
        else,imwrite(Q8,pngClean(n),'Alpha',uint8(255*double(support)));end
        [check,~,alpha]=imread(pngClean(n));
        assert(isequal(check,Q8),'swir:F7APNG','Clean PNG pixel round trip failed.');
        if ~all(support(:)),assert(isequal(alpha>0,support),'swir:F7AAlpha','Clean PNG support differs.');end
        fig=tileFigure(rgb,support,LesionMasks{s},BackgroundMasks{s});
        guard=onCleanup(@()closeFigure(fig));
        print(fig,char(pngROI(n)),'-dpng',sprintf('-r%d',o.Resolution));
        print(fig,char(pdfROI(n)),'-dpdf','-painters');
        savefig(fig,char(fullfile(roi,stem+".fig")));clear guard
        cleanHash(n)=swir.hash_file(pngClean(n));roiHash(n)=swir.hash_file(pngROI(n));
        fprintf('  %s | native crop %d x %d | scored ROI outlines\n',stem,size(rgb,2),size(rgb,1));
    end
    imwrite(uint8(255*double(Supports{s})),fullfile(numeric,subjects(s)+"_support.png"));
    imwrite(uint8(255*double(LesionMasks{s})),fullfile(numeric,subjects(s)+"_lesion_scored.png"));
    imwrite(uint8(255*double(BackgroundMasks{s})),fullfile(numeric,subjects(s)+"_background_scored.png"));
end
Audit.CleanPNG=pngClean;Audit.CleanPNG_SHA256=cleanHash;Audit.ROIPNG=pngROI;Audit.ROIPNG_SHA256=roiHash;Audit.ROIPDF=pdfROI;
writetable(Audit,fullfile(numeric,'A_image_and_roi_sources.csv'));
writetable(Sources,fullfile(numeric,'A_consumed_sources_sha256.csv'));
CropBoxesInclusiveXYXY=crops;Subjects=subjects;ITA=ita;RunID=string(X.Run.ID); %#ok<NASGU>
DisplayRegistration="native shared grid; v2.7 accepted transform is identity"; %#ok<NASGU>
save(fullfile(numeric,'A_cropped_arrays_and_scored_masks.mat'), ...
    'TilesRGB','Supports','LesionMasks','BackgroundMasks','Subjects','ITA', ...
    'CropBoxesInclusiveXYXY','RunID','DisplayRegistration','-v7.3');
fig=montageFigure(TilesRGB,Supports,LesionMasks,BackgroundMasks,ita);
guard=onCleanup(@()closeFigure(fig));
Files.MontagePNG=fullfile(outDir,'Figure7A_labeled_preview.png');
Files.MontagePDF=fullfile(outDir,'Figure7A_labeled_preview.pdf');
print(fig,char(Files.MontagePNG),'-dpng',sprintf('-r%d',o.Resolution));
print(fig,char(Files.MontagePDF),'-dpdf','-painters');
savefig(fig,char(fullfile(outDir,'Figure7A_labeled_preview.fig')));clear guard
Files.CleanPNG=pngClean;Files.ROIPNG=pngROI;Files.ROIPDF=pdfROI;
Files.ROIStyle=struct('LesionColor',[1 1 1],'BackgroundColor',[.14 .90 1], ...
    'UnderlayColor',[.06 .06 .06],'UnderlayWidthPoints',2.2,'ForegroundWidthPoints',1.05, ...
    'LesionStyle',"solid",'BackgroundStyle',"dashed");
Files.CropBoxesInclusiveXYXY=crops;Files.Subjects=subjects;Files.ITA=ita;
end

function crop=legacyCrop(L,U,factor)
[y,x]=find(L);[h,w]=size(L);
side=min([ceil(factor*max(max(x)-min(x)+1,max(y)-min(y)+1)),h,w]);
center=[(min(x)+max(x))/2 (min(y)+max(y))/2];
first=max([1 1],min([w h]-side+1,round(center-(side-1)/2)));
original=[first first+side-1];
[y,x]=find(U);margin=max(4,ceil(.045*max(max(x)-min(x)+1,max(y)-min(y)+1)));
b=[max(1,min(original(1),min(x)-margin)),max(1,min(original(2),min(y)-margin)), ...
    min(w,max(original(3),max(x)+margin)),min(h,max(original(4),max(y)+margin))];
side=max(b(3:4)-b(1:2)+1);
if side<=min(h,w)
    first=round((b(1:2)+b(3:4)-side+1)/2);
    first=max([1 1],min(first,[w h]-side+1));crop=[first first+side-1];
else,crop=b;end
crop=validateCrop(crop,[h w]);
end

function crop=validateCrop(crop,sz)
crop=double(reshape(crop,1,4));
assert(all(isfinite(crop))&&all(crop==fix(crop))&&all(crop>=1)&& ...
    crop(3)>crop(1)&&crop(4)>crop(2)&&crop(3)<=sz(2)&&crop(4)<=sz(1), ...
    'swir:F7ACrop','CropBoxes must contain inclusive integer [x1 y1 x2 y2] inside each grid.');
end

function fig=tileFigure(rgb,support,L,B)
widthMM=24;heightMM=widthMM*size(rgb,1)/size(rgb,2);
fig=newFigure(widthMM,heightMM);
ax=axes('Parent',fig,'Units','normalized','Position',[0 0 1 1]);
drawTile(ax,rgb,support,L,B);
end

function fig=newFigure(w,h)
fig=figure('Visible','off','Color','w','Units','centimeters','Position',[1 1 w/10 h/10], ...
    'PaperUnits','centimeters','PaperSize',[w h]/10,'PaperPositionMode','manual', ...
    'PaperPosition',[0 0 w h]/10,'InvertHardcopy','off','Renderer','painters');
end

function drawTile(ax,rgb,support,L,B)
% Native RGB values are unchanged; invalid common support is transparent over
% white in these presentation assets. Contours trace the exact scored masks.
h=image(ax,rgb);set(h,'AlphaData',double(support));
set(ax,'Color','w','YDir','reverse','DataAspectRatio',[1 1 1], ...
    'XLim',[.5 size(rgb,2)+.5],'YLim',[.5 size(rgb,1)+.5],'Visible','off');
hold(ax,'on');drawROI(ax,B,[.14 .90 1],'--');drawROI(ax,L,[1 1 1],'-');
end

function drawROI(ax,mask,color,style)
[h,w]=size(mask);p=zeros(h+2,w+2);p(2:end-1,2:end-1)=mask;
contour(ax,0:w+1,0:h+1,p,[.5 .5],'LineColor',[.06 .06 .06], ...
    'LineWidth',2.2,'LineStyle','-');
contour(ax,0:w+1,0:h+1,p,[.5 .5],'LineColor',color, ...
    'LineWidth',1.05,'LineStyle',style);
end

function fig=montageFigure(T,S,L,B,ita)
fig=newFigure(192,43);gap=.003;left=.008;groupGap=.014;
tileW=(1-2*left-groupGap-6*gap)/8;tileY=.14;tileH=.66;
for s=1:2
    start=left+(s-1)*(4*tileW+3*gap+groupGap);
    for j=1:4
        ax=axes('Parent',fig,'Position',[start+(j-1)*(tileW+gap) tileY tileW tileH]);
        drawTile(ax,T{s,j},S{s},L{s},B{s});
        labels={'Before','5 min','Before','5 min'};
        smallText(fig,[start+(j-1)*(tileW+gap) .805 tileW .05],labels{j},7.5,'normal');
    end
    for k=1:2
        labels={'Photography','Encoded SWIR'};
        smallText(fig,[start+(k-1)*2*(tileW+gap) .86 2*tileW+gap .055],labels{k},8,'bold');
    end
    smallText(fig,[start .925 4*tileW+3*gap .06],sprintf('ITA = %+.1f%c',ita(s),176),8.5,'bold');
end
smallText(fig,[.002 .925 .025 .07],'A',11,'bold');
smallText(fig,[.12 .025 .76 .065], ...
    'White solid: wheal-site ROI     Cyan dashed: background ROI',7.5,'normal');
end

function smallText(fig,pos,s,font,weight)
annotation(fig,'textbox',pos,'String',s,'EdgeColor','none','Margin',0, ...
    'HorizontalAlignment','center','VerticalAlignment','middle', ...
    'FontName','Arial','FontSize',font,'FontWeight',weight,'Interpreter','none');
end

function closeFigure(fig)
if isgraphics(fig),close(fig);end
end
