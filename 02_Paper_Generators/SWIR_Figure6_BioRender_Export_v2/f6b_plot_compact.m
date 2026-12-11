function [Files, Source] = f6b_plot_compact(S, outDir, readerID, varargin)
%F6B_PLOT_COMPACT Export compact Figure 6B/C from locked cohort summaries.
%   [Files, Source] = f6b_plot_compact(S, outDir, readerID) reads the exact
%   saved estimates and participant-bootstrap intervals in condition_summary.
%   It performs no image processing, ROI measurement, or new statistical fit.
%
%   Panel B: nine mean DeltaE values; BootstrapMeanCIL/BootstrapMeanCIU.
%   Panel C: 21 median joint/component BD values; MedianCIL/MedianCIU.
%   The green unencoded and blue encoded bands match the historical compact
%   figure. VIS/NIR squares are orange, SWIR circles purple, and photography
%   triangles gray; encoding changes open markers to filled markers.
%
%   S must be the current run's verified locked condition_summary.csv table.
%   outDir must be an export directory outside the locked tables/code tree.
%   Existing files with the same names are never overwritten by this helper.
%
%   Name-value options:
%     'RequireN24'   true (default). Require all 24 participants in every row.
%     'Resolution'   600 (default), PNG resolution in dots per inch.
%     'Visible'      'off' (default) or 'on'; figures close after export.
%     'Palette'      struct with SWIR, VISNIR, Photo, UnencodedBand,
%                    EncodedBand RGB triplets in [0,1].
%
%   Files contains PanelB/PanelC structs with PNG, PDF, SVG, FIG, and ValuesCSV
%   paths, plus SourceCSV and Palette. Source is the combined 30-row table,
%   including exact coordinates, statistics, confidence bounds, and row keys.
%
%   Layout is adapted from the study's f56_figure5_style and
%   paper16_condition_style, using current locked numbers. Requires the MATLAB
%   graphics functions used by this project's figure pipeline. No Image
%   Processing Toolbox is used by this plotting helper.

    if nargin < 3 || isempty(readerID), readerID = "reader01"; end
    assert(istable(S), 'swir:F6PlotInput', 'S must be a table.');
    outDir = string(outDir); readerID = string(readerID);
    assert(isscalar(outDir) && strlength(outDir) > 0 && ...
        isscalar(readerID) && strlength(readerID) > 0, ...
        'swir:F6PlotInput', 'outDir and readerID must be nonempty scalars.');
    ip = inputParser;
    addParameter(ip, 'RequireN24', true, @(x)islogical(x) && isscalar(x));
    addParameter(ip, 'Resolution', 600, @(x)isnumeric(x) && isscalar(x) && ...
        isfinite(x) && x >= 72 && x <= 2400 && x == fix(x));
    addParameter(ip, 'Visible', 'off', @(x)isscalar(string(x)) && ...
        any(string(x) == ["off","on"]));
    addParameter(ip, 'Palette', defaultPalette(), @isstruct);
    parse(ip, varargin{:}); o = ip.Results;
    P = validatePalette(o.Palette);

    required = ["RunID","ReaderID","ConditionName","Metric","N", ...
        "Mean","Median","PrimaryStatistic","Estimate", ...
        "BootstrapMeanCIL","BootstrapMeanCIU","MedianCIL","MedianCIU", ...
        "ExpectedN","MissingN","Status","CompleteCohort"];
    assert(all(ismember(required,string(S.Properties.VariableNames))), ...
        'swir:F6PlotSchema', 'condition_summary is missing required columns: %s.', ...
        strjoin(required(~ismember(required,string(S.Properties.VariableNames))),', '));
    names = conditionNames(); styles = conditionStyles(P);
    isReader = string(S.ReaderID) == readerID;
    assert(any(isReader), 'swir:F6PlotReader', 'No rows for %s.', readerID);
    runIDs = unique(string(S.RunID(isReader)));
    assert(numel(runIDs) == 1 && ~ismissing(runIDs) && strlength(runIDs) > 0, ...
        'swir:F6PlotRun', 'One nonempty source RunID is required for this reader.');

    % Exact legacy compact layout positions and horizontal modality offsets.
    deltaX = [0 .89 1.89 1.11 2.11 3.29 4.29 3.51 4.51];
    bdTicks = [1.18 2.03 2.88 4.06 5.23; 6.63 7.48 8.33 9.51 10.68];
    deltaRows = cell(9,1); bdRows = cell(21,1); b = 0;
    for j = 1:9
        [q,k] = getRow(S,readerID,names(j),"DeltaE_CIE76",o.RequireN24);
        deltaRows{j} = plotRow(q,k,"B",styles(j),"RGB",deltaX(j), ...
            "mean","BootstrapMeanCIL","BootstrapMeanCIU");
        [q,k] = getRow(S,readerID,names(j),"BhattacharyyaRGB",o.RequireN24);
        st = styles(j); group = 1 + double(st.Filled);
        dodge = .18 * (2 * double(st.Family == "SWIR") - 1);
        if st.Family == "Photo"
            x = 0; signal = "Photo";
        elseif st.Stretched
            x = bdTicks(group,5) + dodge; signal = "RGB+";
        else
            x = bdTicks(group,4) + dodge; signal = "RGB";
        end
        b = b + 1;
        bdRows{b} = plotRow(q,k,"C",st,signal,x,"median","MedianCIL","MedianCIU");
        if signal == "RGB"
            channels = ["R","G","B"];
            for c = 1:3
                [q,k] = getRow(S,readerID,names(j),"BD_"+channels(c),o.RequireN24);
                b = b + 1;
                bdRows{b} = plotRow(q,k,"C",st,channels(c),bdTicks(group,c)+dodge, ...
                    "median","MedianCIL","MedianCIU");
            end
        end
    end
    assert(b == 21, 'swir:F6PlotCount', 'Expected 21 BD markers.');
    D = vertcat(deltaRows{:}); B = vertcat(bdRows{:}); Source = [D;B];
    assert(numel(unique(Source.N)) == 1, 'swir:F6PlotCohort', ...
        'All plotted summaries must have the same participant denominator.');

    if ~isfolder(outDir), mkdir(outDir); end
    Files = struct();
    Files.PanelB = outputFiles(outDir,'B_DeltaE_compact');
    Files.PanelC = outputFiles(outDir,'C_BD_compact');
    Files.SourceCSV = fullfile(outDir,'BC_locked_plot_values.csv');
    Files.Palette = P;
    assertFresh(Files.PanelB); assertFresh(Files.PanelC);
    assert(~isfile(Files.SourceCSV), 'swir:F6PlotExists', ...
        'Existing plot CSV: %s. Use a new output directory.',Files.SourceCSV);

    % Use exact saved interval limits, not errorbar distances. A percentile
    % interval need not contain the estimate in every possible dataset.
    f = makeFigure(61,61,o.Visible);
    guard = onCleanup(@()closeFigure(f));
    ax = newAxes(f,[11.3 16.5 47.7 38.5],61,61);
    drawDelta(ax,D,styles,P);
    panelLetter(f,1,'B',61,61); modalityKey(f,styles,61,61);
    exportPanel(f,Files.PanelB,o.Resolution); clear guard

    f = makeFigure(119,61,o.Visible);
    guard = onCleanup(@()closeFigure(f));
    ax = newAxes(f,[13.5 16.5 103 38.5],119,61);
    drawBD(ax,B,styles,P);
    panelLetter(f,1,'C',119,61); modalityKey(f,styles,119,61);
    exportPanel(f,Files.PanelC,o.Resolution); clear guard

    writetable(D,Files.PanelB.ValuesCSV);
    writetable(B,Files.PanelC.ValuesCSV);
    writetable(Source,Files.SourceCSV);
end

function names = conditionNames()
    names = ["iPhone_RGB","Raw_VISNIR_noStretch","Raw_VISNIR_historicalStretch", ...
        "Raw_SWIR_noStretch","Raw_SWIR_historicalStretch","Encoded_VISNIR_noStretch", ...
        "Encoded_VISNIR_historicalStretch","Encoded_SWIR_noStretch","Encoded_SWIR_historicalStretch"];
end

function P = defaultPalette()
    P = struct('SWIR',[123 50 148]/255,'VISNIR',[212 119 16]/255, ...
        'Photo',[109 117 128]/255,'UnencodedBand',[237 244 237]/255, ...
        'EncodedBand',[236 243 250]/255);
end

function P = validatePalette(P)
    required = {'SWIR','VISNIR','Photo','UnencodedBand','EncodedBand'};
    assert(isscalar(P) && all(isfield(P,required)), 'swir:F6Palette', ...
        'Palette requires SWIR, VISNIR, Photo, UnencodedBand, EncodedBand.');
    for j = 1:numel(required)
        v = P.(required{j});
        assert(isnumeric(v) && isequal(size(v),[1 3]) && all(isfinite(v)) && ...
            all(v>=0 & v<=1), 'swir:F6Palette', 'Invalid RGB triplet: %s.',required{j});
    end
end

function styles = conditionStyles(P)
    names = conditionNames();
    template = struct('ConditionName',"",'Family',"",'Color',[0 0 0], ...
        'Marker','o','Filled',false,'Stretched',false);
    styles = repmat(template,9,1);
    for j = 1:9
        n = names(j); styles(j).ConditionName = n;
        styles(j).Filled = startsWith(n,"Encoded_");
        styles(j).Stretched = endsWith(n,"historicalStretch");
        if n == "iPhone_RGB"
            styles(j).Family = "Photo"; styles(j).Color = P.Photo; styles(j).Marker = '^';
        elseif contains(n,"_SWIR_")
            styles(j).Family = "SWIR"; styles(j).Color = P.SWIR; styles(j).Marker = 'o';
        else
            styles(j).Family = "VISNIR"; styles(j).Color = P.VISNIR; styles(j).Marker = 's';
        end
    end
end

function [q,k] = getRow(S,readerID,condition,metric,requireN24)
    k = find(string(S.ReaderID)==readerID & string(S.ConditionName)==condition & string(S.Metric)==metric);
    assert(isscalar(k), 'swir:F6PlotSummary', ...
        'Expected one summary for %s / %s / %s; found %d.',readerID,condition,metric,numel(k));
    q = S(k,:);
    assert(isnumeric(q.N) && isscalar(q.N) && isfinite(q.N) && q.N>0 && ...
        isnumeric(q.ExpectedN) && q.N==q.ExpectedN && ...
        isnumeric(q.MissingN) && q.MissingN==0 && ...
        lower(string(q.Status))=="complete" && scalarTrue(q.CompleteCohort), ...
        'swir:F6PlotCohort', 'Incomplete cohort row: %s / %s.',condition,metric);
    if requireN24
        assert(q.N==24 && q.ExpectedN==24, 'swir:F6PlotCohort', ...
            'Expected all 24 participants: %s / %s has N=%g.',condition,metric,q.N);
    end
end

function yes = scalarTrue(v)
    if islogical(v) || isnumeric(v)
        yes = isscalar(v) && isfinite(double(v)) && double(v)==1;
    else
        s=lower(strtrim(string(v))); yes=isscalar(s) && ~ismissing(s) && any(s==["true","1"]);
    end
end

function T = plotRow(q,sourceRow,panel,s,signal,x,stat,lowerColumn,upperColumn)
    assert(string(q.PrimaryStatistic)==stat, 'swir:F6PlotStatistic', ...
        'Expected %s for %s / %s.',stat,string(q.ConditionName),string(q.Metric));
    est = q.Estimate; lo = q.(lowerColumn); hi = q.(upperColumn);
    if stat=="mean", direct=q.Mean; else, direct=q.Median; end
    assert(isnumeric(est) && isnumeric(lo) && isnumeric(hi) && isnumeric(direct) && ...
        all(isfinite([est lo hi direct])) && lo>=-1e-10 && hi>=lo && est>=-1e-10 && ...
        abs(est-direct)<=1e-10*max(1,abs(direct)), ...
        'swir:F6PlotValue', 'Invalid saved estimate/interval for %s / %s.', ...
        string(q.ConditionName),string(q.Metric));
    T = table(panel,string(q.RunID),string(q.ReaderID),string(q.ConditionName), ...
        string(q.Metric),stat,q.N,est,lo,hi,s.Family,s.Filled,s.Stretched,signal,x, ...
        string(s.Marker),s.Filled,sourceRow,"Estimate",lowerColumn,upperColumn, ...
        'VariableNames',{'Panel','RunID','ReaderID','ConditionName','Metric','Statistic', ...
        'N','Estimate','CIL','CIU','Family','Encoded','Stretched','Signal','X','Marker', ...
        'Filled','SourceRow','SourceEstimateColumn','SourceLowerCIColumn','SourceUpperCIColumn'});
end

function F = outputFiles(outDir,stem)
    F=struct('PNG',fullfile(outDir,stem+".png"),'PDF',fullfile(outDir,stem+".pdf"), ...
        'SVG',fullfile(outDir,stem+".svg"),'FIG',fullfile(outDir,stem+".fig"), ...
        'ValuesCSV',fullfile(outDir,stem+"_values.csv"));
end

function assertFresh(F)
    names=fieldnames(F);
    for j=1:numel(names)
        assert(~isfile(F.(names{j})), 'swir:F6PlotExists', ...
            'Existing export: %s. Use a new output directory.',F.(names{j}));
    end
end

function f = makeFigure(widthMM,heightMM,visible)
    f=figure('Visible',char(visible),'Units','centimeters', ...
        'Position',[2 2 widthMM/10 heightMM/10],'Color','w', ...
        'Renderer','painters','PaperPositionMode','auto');
end

function ax = newAxes(f,box,W,H)
    ax=axes(f,'Units','normalized','Position',box./[W H W H],'Color','w', ...
        'FontName','Arial','FontSize',8.5,'LineWidth',.8,'TickDir','out', ...
        'TickLength',[.008 .008],'Box','off','XGrid','off','YGrid','on', ...
        'GridColor',[.48 .52 .55],'GridAlpha',.21,'Layer','top','SortMethod','childorder');
    hold(ax,'on');
end

function bands(ax,cuts,P)
    y=ylim(ax); colors=[P.UnencodedBand;P.EncodedBand];
    labels={'Unencoded','Encoded'};
    for j=1:2
        x=cuts(j:j+1);
        patch(ax,x([1 2 2 1]),y([1 1 2 2]),colors(j,:), ...
            'EdgeColor','none','HandleVisibility','off','HitTest','off','PickableParts','none');
        text(ax,mean(x),y(1)+.93*diff(y),labels{j},'FontSize',8.2,'FontWeight','bold', ...
            'Color',[.16 .20 .24],'HorizontalAlignment','center','VerticalAlignment','middle');
    end
end

function drawDelta(ax,T,styles,P)
    top=max(1e-6,1.23*max([T.Estimate;T.CIU]));
    xlim(ax,[-.5 4.9]); ylim(ax,[0 top]);
    ax.XTick=[0 1 2 3.4 4.4]; ax.XTickLabel={'Photo','-','+','-','+'};
    xlabel(ax,'Display stretch','FontSize',9);
    ylabel(ax,'Displayed \DeltaE_{76}','FontSize',10);
    bands(ax,[.5 2.7 4.9],P);
    for pair={[2 3],[4 5],[6 7],[8 9]}
        k=pair{1}; plot(ax,T.X(k),T.Estimate(k),'-','Color',styles(k(1)).Color,'LineWidth',1.6);
    end
    for j=1:height(T), drawPoint(ax,T(j,:),styles(j),5.3,.048); end
end

function drawBD(ax,T,styles,P)
    top=max(1e-6,1.20*max([T.Estimate;T.CIU]));
    xlim(ax,[-.5 11.2]); ylim(ax,[-.033*top top]); ax.YTick=ax.YTick(ax.YTick>=0);
    ax.XTick=[0 1.18 2.03 2.88 4.06 5.23 6.63 7.48 8.33 9.51 10.68];
    ax.XTickLabel={'Photo','R','G','B','RGB','RGB+','R','G','B','RGB','RGB+'};
    ax.XTickLabelRotation=0;
    ylabel(ax,'Bhattacharyya distance','FontSize',10);
    xlabel(ax,'RGB+ = joint RGB after display stretch','FontSize',9);
    bands(ax,[.59 5.93 11.2],P);
    isJoint=ismember(T.Signal,["RGB","RGB+"]);
    for family=["VISNIR","SWIR"]
        for encoded=[false true]
            pair=sortrows(T(T.Family==family & T.Encoded==encoded & isJoint,:),'X');
            assert(height(pair)==2,'swir:F6PlotPair','Expected RGB and RGB+ in each family/encoding pair.');
            st=getStyle(styles,pair.ConditionName(1));
            plot(ax,pair.X,pair.Estimate,'-','Color',st.Color,'LineWidth',1.6);
        end
    end
    for j=1:height(T)
        st=getStyle(styles,T.ConditionName(j)); ms=4.5;
        if isJoint(j) || T.Signal(j)=="Photo", ms=5.3; end
        drawPoint(ax,T(j,:),st,ms,.072);
    end
end

function s = getStyle(styles,name)
    k=find(string({styles.ConditionName})==string(name));
    assert(isscalar(k),'swir:F6PlotStyle','Unknown or repeated condition style.'); s=styles(k);
end

function drawPoint(ax,z,s,markerSize,cap)
    plot(ax,[z.X z.X],[z.CIL z.CIU],'-','Color',s.Color,'LineWidth',.92);
    for y=[z.CIL z.CIU]
        plot(ax,z.X+[-cap cap],[y y],'-','Color',s.Color,'LineWidth',.92);
    end
    face='w'; if s.Filled, face=s.Color; end
    plot(ax,z.X,z.Estimate,'LineStyle','none','Marker',s.Marker,'MarkerSize',markerSize, ...
        'MarkerEdgeColor',s.Color,'MarkerFaceColor',face,'LineWidth',1.05);
end

function panelLetter(f,x,label,W,H)
    annotation(f,'textbox',[x/W (H-5.5)/H 5/W 5/H],'String',label, ...
        'EdgeColor','none','Margin',0,'FontName','Arial','FontSize',12,'FontWeight','bold');
end

function modalityKey(f,styles,W,H)
    span=50;
    ax=axes(f,'Position',[(W-span)/(2*W) 1/H span/W 5/H], ...
        'XLim',[0 span],'YLim',[0 1],'Visible','off','Color','none'); hold(ax,'on');
    x=[2 18 36]; indices=[4 2 1]; labels={'SWIR','VIS/NIR','Photo'};
    for j=1:3
        s=styles(indices(j));
        plot(ax,x(j),.5,'LineStyle','none','Marker',s.Marker,'MarkerSize',5.3, ...
            'MarkerEdgeColor',s.Color,'MarkerFaceColor','w','LineWidth',1.05);
        text(ax,x(j)+2.6,.5,labels{j},'FontName','Arial','FontSize',8.3,'VerticalAlignment','middle');
    end
end

function exportPanel(f,F,resolution)
    drawnow;
    savefig(f,char(F.FIG));
    exportgraphics(f,char(F.PNG),'Resolution',resolution,'BackgroundColor','white');
    exportgraphics(f,char(F.PDF),'ContentType','vector','BackgroundColor','white');
    % PRINT supports vector SVG in MATLAB releases predating SVG support in
    % EXPORTGRAPHICS. Solid color bands avoid transparency rasterization.
    print(f,char(F.SVG),'-dsvg','-painters');
end

function closeFigure(f)
    if isgraphics(f), close(f); end
end
