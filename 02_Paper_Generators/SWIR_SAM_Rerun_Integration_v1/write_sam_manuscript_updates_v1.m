function Report = write_sam_manuscript_updates_v1(outputRoot, AllSummary, AllParticipantGain, ModelReport)
%WRITE_SAM_MANUSCRIPT_UPDATES_V1 Draft SAM manuscript updates from scored data.
%   Report = write_sam_manuscript_updates_v1(outputRoot,Q,D,ModelReport)
%   reads the already calculated model summary Q and participant gains D.
%   It does not rerun inference, calculate new confidence intervals, or alter
%   the human results. Outputs are CSV, Markdown and plain-text update sheets
%   in outputRoot/manuscript_updates. No manuscript DOCX is changed.
%
%   Q must contain Method,Label,N,Gain,GainLo,GainHi,Slope,SlopeLo,SlopeHi,
%   DiceWheal,DiceWhealLo,DiceWhealHi,DiceBackground,DiceBackgroundLo,
%   DiceBackgroundHi. Dice bounds are Q1/Q3, not confidence limits.
%   D must contain Subject,Method,ITA,SWIRDeltaE,PhotoDeltaE,Gain.
%
%   Optional ModelReport.TableS2B contains already calculated paired-ROC and
%   exploratory group results with the documented fields in read_s2b below.
%   Missing values stay PENDING; nominal five-minute measurements are never
%   substituted for paired pre/post ROC scores. Protocol confirmation is
%   separate from numerical completeness and defaults to pending. Optional
%   ModelReport.PreviousManuscriptValuesFile identifies the audited four-row
%   old Table S2B CSV, enabling a comparison of the 16 printed table cells.

    if nargin < 4 || isempty(ModelReport), ModelReport = struct(); end
    assert(istable(AllSummary) && istable(AllParticipantGain), ...
        'swir:SAMManuscriptInput','Summary and participant gains must be tables.');
    out = fullfile(char(string(outputRoot)), 'manuscript_updates');
    if ~isfolder(out), mkdir(out); end

    models = ["sam_v2_one_click_box_raw"; "sam_v2_one_click_box_encoded"; ...
              "medsam_one_click_box_raw"; "medsam_one_click_box_encoded"];
    humans = ["reader01"; "reader02"; "reader03"; "reader04"];
    labels = ["SAM 2.1, unencoded"; "SAM 2.1, encoded"; ...
              "MedSAM, unencoded"; "MedSAM, encoded"];
    required = {'Method','Label','N','Gain','GainLo','GainHi','Slope','SlopeLo','SlopeHi', ...
        'DiceWheal','DiceWhealLo','DiceWhealHi','DiceBackground','DiceBackgroundLo','DiceBackgroundHi'};
    require_columns(AllSummary, required, 'AllSummary');
    require_columns(AllParticipantGain, ...
        {'Subject','Method','ITA','SWIRDeltaE','PhotoDeltaE','Gain'}, 'AllParticipantGain');
    Q = AllSummary; D = AllParticipantGain;
    Q.Method = string(Q.Method); Q.Label = string(Q.Label);
    D.Method = string(D.Method); D.Subject = string(D.Subject);
    for k = 3:numel(required), Q.(required{k}) = numeric_column(Q.(required{k})); end
    for f = ["ITA","SWIRDeltaE","PhotoDeltaE","Gain"]
        D.(char(f)) = numeric_column(D.(char(f)));
    end
    row = zeros(4,1);
    for k = 1:4
        hit = find(Q.Method == models(k));
        assert(numel(hit)==1,'swir:SAMManuscriptModel', ...
            'Expected one summary row for %s.',char(models(k)));
        row(k) = hit;
    end
    M = Q(row,required); M.Label = labels;
    M.ScoredRows = zeros(4,1); M.UniqueSubjects = zeros(4,1);
    M.FiniteGains = zeros(4,1); M.PositiveGains = zeros(4,1);
    M.MinimumGain = nan(4,1); M.MaximumGain = nan(4,1);
    M.Complete24 = false(4,1); M.All24Positive = false(4,1);
    M.MeanGainCIAboveZero = false(4,1); M.HC3IntervalIncludesZero = false(4,1);
    M.GainIdentityMatches = false(4,1); M.SummaryGainMatchesMean = false(4,1);
    M.DiceSummaryValid = false(4,1);
    expectedSubjects = string(compose('subj_%02d',(7:30)'));
    checks = table(strings(0,1),strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        'VariableNames',{'Location','Method','Claim','Status','Details'});
    for k=1:4
        x = D(D.Method==models(k),:);
        finite = isfinite(x.Gain) & isfinite(x.SWIRDeltaE) & ...
            isfinite(x.PhotoDeltaE) & isfinite(x.ITA);
        M.ScoredRows(k) = height(x); M.UniqueSubjects(k)=numel(unique(x.Subject));
        M.FiniteGains(k)=sum(finite); M.PositiveGains(k)=sum(finite & x.Gain>0);
        if any(finite)
            M.MinimumGain(k)=min(x.Gain(finite)); M.MaximumGain(k)=max(x.Gain(finite));
        end
        subjectMatch = height(x)==24 && numel(unique(x.Subject))==24 && ...
            isequal(sort(x.Subject),sort(expectedSubjects));
        M.Complete24(k) = M.N(k)==24 && subjectMatch && all(finite);
        M.GainIdentityMatches(k) = ~isempty(x) && all(finite) && ...
            all(abs(x.Gain-(x.SWIRDeltaE-x.PhotoDeltaE)) <= 1e-8);
        M.SummaryGainMatchesMean(k) = ~isempty(x) && all(finite) && ...
            isfinite(M.Gain(k)) && abs(M.Gain(k)-mean(x.Gain))<=1e-8;
        M.All24Positive(k) = M.Complete24(k) && M.GainIdentityMatches(k) && M.SummaryGainMatchesMean(k) && all(x.Gain>0);
        M.MeanGainCIAboveZero(k) = valid_interval(M.Gain(k),M.GainLo(k),M.GainHi(k)) && M.GainLo(k)>0;
        M.HC3IntervalIncludesZero(k) = valid_interval(M.Slope(k),M.SlopeLo(k),M.SlopeHi(k)) && ...
            M.SlopeLo(k)<=0 && M.SlopeHi(k)>=0;
        M.DiceSummaryValid(k) = valid_interval(M.DiceWheal(k),M.DiceWhealLo(k),M.DiceWhealHi(k)) && ...
            valid_interval(M.DiceBackground(k),M.DiceBackgroundLo(k),M.DiceBackgroundHi(k)) && ...
            all([M.DiceWhealLo(k),M.DiceBackgroundLo(k)]>=0) && ...
            all([M.DiceWhealHi(k),M.DiceBackgroundHi(k)]<=1);
        checks = add_check(checks,'Main P143; Supplement P032/P081/P092',models(k), ...
            '24 valid nominal participant measurements',pass_check(M.Complete24(k)), ...
            sprintf('Declared N=%g; rows=%d; unique subjects=%d; finite=%d.',M.N(k),height(x),M.UniqueSubjects(k),M.FiniteGains(k)));
        checks = add_check(checks,'Measurement identity',models(k), ...
            'Gain equals final SWIR DeltaE minus photography DeltaE',pass_check(M.GainIdentityMatches(k)), ...
            'Absolute tolerance 1e-8; this checks nominal measurement consistency.');
        checks = add_check(checks,'Summary identity',models(k), ...
            'Summary mean gain matches participant measurements',pass_check(M.SummaryGainMatchesMean(k)), ...
            'Absolute tolerance 1e-8; no new uncertainty interval is calculated.');
        checks = add_check(checks,'Main P143/P156',models(k), ...
            'SWIR gain positive in all 24 participants',pass_check(M.All24Positive(k)), ...
            sprintf('Positive gains=%d; minimum=%g; maximum=%g.',M.PositiveGains(k),M.MinimumGain(k),M.MaximumGain(k)));
        checks = add_check(checks,'Figure S11A',models(k), ...
            'Mean-gain bootstrap interval above zero',pass_check(M.MeanGainCIAboveZero(k)), ...
            sprintf('Mean=%g; 95%% interval=[%g,%g].',M.Gain(k),M.GainLo(k),M.GainHi(k)));
        checks = add_check(checks,'Main P143; Figure S11B',models(k), ...
            'HC3 slope interval includes zero',pass_check(M.HC3IntervalIncludesZero(k)), ...
            sprintf('Slope per 10 degrees=%g; 95%% HC3 interval=[%g,%g].',M.Slope(k),M.SlopeLo(k),M.SlopeHi(k)));
        checks = add_check(checks,'Figure S11C',models(k), ...
            'Finite Dice median and ordered IQR in [0,1]',pass_check(M.DiceSummaryValid(k)), ...
            'Dice bars summarize Q1 to Q3, not a confidence interval.');
    end

    S = read_s2b(ModelReport, models, labels);
    OldNew = compare_previous_s2b(ModelReport,S,models,labels);
    for k=1:4
        checks=add_check(checks,'Supplement P049; Table S2B',models(k), ...
            'Paired AUC-gain bootstrap interval above zero',S.AUCGainClaimStatus(k), ...
            sprintf('AUC gain=%g; interval=[%g,%g]; table status=%s.',S.AUCGain(k),S.AUCGainLo(k),S.AUCGainHi(k),char(S.Status(k))));
        checks=add_check(checks,'Supplement P049; Table S2B',models(k), ...
            'Darker-minus-lighter Welch interval includes zero',S.GroupClaimStatus(k), ...
            sprintf('Difference=%g; interval=[%g,%g]; groups=%g/%g.',S.GroupDifference(k),S.GroupDifferenceLo(k),S.GroupDifferenceHi(k),S.NDarker(k),S.NLighter(k)));
    end

    protocolConfirmed = isfield(ModelReport,'ProtocolConfirmed') && ...
        islogical(ModelReport.ProtocolConfirmed) && isscalar(ModelReport.ProtocolConfirmed) && ModelReport.ProtocolConfirmed;
    if protocolConfirmed
        protocolStatus = "CONFIRMED_BY_INPUT_REPORT";
        protocolNote = "The input report marks inference protocol provenance as confirmed; retain the confirmation record with the analysis.";
    else
        protocolStatus = "PENDING";
        protocolNote = "The requested clarification about inference input rendering and saved click/box coordinates remains pending. Preserve only methods details supported by the inference record or that clarification. Missing runtime metadata alone does not prevent reporting the scored results.";
    end
    checks=add_check(checks,'Main P060; Supplement P030-P032',"all_models", ...
        'Rerun inference protocol confirmed',protocolStatus,protocolNote);

    HumanCheck = evaluate_humans(Q,D,humans,expectedSubjects);
    allModelsPositive = all(M.All24Positive);
    allModelsSlopeZero = all(M.Complete24 & M.HC3IntervalIncludesZero);
    allEightPositive = allModelsPositive && HumanCheck.All24Positive;
    allEightSlopeZero = allModelsSlopeZero && HumanCheck.AllHC3IncludeZero;

    txt = strings(0,1);
    txt(end+1) = "SAM manuscript update sheet — values calculated from the supplied rerun masks";
    txt(end+1) = "";
    txt(end+1) = "Protocol status: " + protocolStatus + ". " + protocolNote;
    txt(end+1) = "Numerical similarity to archived results is not asserted by this report. Nominal and paired-ROC quantities are kept separate.";
    txt(end+1) = "";
    txt(end+1) = "FIGURE S11 NUMBERS (human rows remain their current locked values)";
    for k=1:4
        txt(end+1) = sprintf('%s: N=%g; positive nominal gains %d/%d; gain %.2f [%.2f, %.2f]; slope per 10 degrees ITA %+.2f [%+.2f, %+.2f].', ...
            char(labels(k)),M.N(k),M.PositiveGains(k),M.ScoredRows(k),M.Gain(k),M.GainLo(k),M.GainHi(k),M.Slope(k),M.SlopeLo(k),M.SlopeHi(k));
        txt(end+1) = sprintf('  Dice versus Reader 1: wheal median %.3f [IQR %.3f, %.3f]; background median %.3f [IQR %.3f, %.3f].', ...
            M.DiceWheal(k),M.DiceWhealLo(k),M.DiceWhealHi(k),M.DiceBackground(k),M.DiceBackgroundLo(k),M.DiceBackgroundHi(k));
    end
    txt(end+1) = "Intervals above are participant-bootstrap 95% for mean gains, HC3 95% for slopes, and interquartile ranges for Dice.";
    txt(end+1) = "";
    txt(end+1) = "MAIN RESULTS — ROI sensitivity (P143)";
    if allEightPositive
        txt(end+1) = "Final SWIR DeltaE exceeded photographic DeltaE in all 24 participants for each of the four readers and each of the four prompt-guided configurations, although the magnitude of the gain varied (Figure S11A, D).";
    else
        txt(end+1) = "CHECK: Do not retain the claim that all eight ROI definitions give a positive SWIR gain in every participant. Inspect model_claim_checks.csv; one or more sign, denominator, identity, or human-reference checks did not pass.";
    end
    if allEightSlopeZero
        txt(end+1) = "The confidence intervals for the final SWIR DeltaE-ITA slopes included zero for all eight ROI definitions (Figure S11B).";
    else
        txt(end+1) = "CHECK: Do not retain the all-eight slope-interval claim. Inspect the model and human HC3 intervals and denominators.";
    end
    txt(end+1) = "Figure S11C shows wheal and background mask overlap with Reader 1. Table S2A reports interreader contrast agreement, and Table S2B gives the known-site AUCs and exploratory pigmentation-group comparisons for the prompt-guided ROIs.";
    txt(end+1) = "";
    txt(end+1) = "MAIN DISCUSSION — ROI sensitivity (P156)";
    if allEightPositive
        txt(end+1) = "The four human readers and four one-click segmentation configurations drew different boundaries, and the magnitude of the measured contrast gain varied with those choices. Across all eight sets of delineations, SWIR wheal-to-background contrast (DeltaE) exceeded photographic contrast in every participant (Figure S11).";
    else
        txt(end+1) = "CHECK: Revise the universal every-participant advantage claim to match the observed counts and configurations. Do not use a positive mean confidence interval as a substitute for positivity in every participant.";
    end
    txt(end+1) = "The separate human-reader boundary/background perturbation results do not change merely because model masks are rerun.";
    txt(end+1) = "";
    txt(end+1) = "SUPPLEMENTARY ROI SENSITIVITY RESULTS (P049)";
    if all(S.AUCGainClaimStatus=="PASS") && all(S.GroupClaimStatus=="PASS")
        txt(end+1) = "With all four prompt-guided ROI configurations, the paired SWIR-photography AUC difference had a bootstrap interval above zero, and each darker-minus-lighter SWIR DeltaE confidence interval included zero (Table S2B).";
    else
        txt(end+1) = "CHECK/PENDING: Do not retain the joint all-four AUC/group conclusion until the paired-ROC and Welch-group checks pass. See Table_S2B_model_updates.csv and model_claim_checks.csv. Missing paired-ROC results cannot be filled from nominal five-minute gains.";
    end
    txt(end+1) = "These comparisons assess ROI selection on the existing images. Repeatability across new acquisitions or sessions remains to be tested.";
    txt(end+1) = "";
    txt(end+1) = "TABLE S2B — model rows only; keep the corrected Reader 1 row";
    for k=1:4
        txt(end+1) = sprintf('%s | %s | SWIR AUC %s | photography AUC %s | paired AUC gain %s | darker-minus-lighter SWIR DeltaE %s', ...
            char(labels(k)),char(S.Status(k)),format_interval(S.SWIRAUC(k),S.SWIRAUCLo(k),S.SWIRAUCHi(k),3), ...
            format_interval(S.PhotoAUC(k),S.PhotoAUCLo(k),S.PhotoAUCHi(k),3), ...
            format_interval(S.AUCGain(k),S.AUCGainLo(k),S.AUCGainHi(k),3), ...
            format_interval(S.GroupDifference(k),S.GroupDifferenceLo(k),S.GroupDifferenceHi(k),2));
    end
    txt(end+1) = "AUC intervals must be paired-participant bootstrap 95%; group intervals must be Welch 95%. Confirm 24 paired participants and 12 per group before retaining those denominators.";
    if ~isempty(OldNew)
        txt(end+1) = "The accompanying Table_S2B_old_vs_new_display.csv lists all 16 old and new printed cells. This compares manuscript precision only; it does not estimate unrounded historical values.";
        for k=1:height(OldNew)
            txt(end+1) = OldNew.Label(k) + " — " + OldNew.Metric(k) + ": " + ...
                OldNew.OldDisplay(k) + " -> " + OldNew.NewDisplay(k) + " (" + OldNew.DisplayComparison(k) + ").";
        end
    end
    txt(end+1) = "";
    txt(end+1) = "DEFINITE PRESENTATION EDITS (independent of numerical results)";
    txt(end+1) = "Supplement P028: We summarize the Dice coefficients as the median and interquartile range for the wheal and background separately (Figure S11C).";
    txt(end+1) = "Figure S11C caption: Median Dice overlap with Reader 1 for the wheal and background ROIs; horizontal bars show the interquartile range.";
    txt(end+1) = "Figure S11D caption: Gray vertical lines span the minimum to maximum of the four human-reader values for each participant; they do not represent confidence intervals.";
    txt(end+1) = "Figure S11D uses SAM 2.1, unencoded input, one click plus box. Do not connect different participants or use the obsolete two-click/six-configuration design.";
    txt(end+1) = "Encoded/unencoded identify the segmentation input. Every SWIR contrast measurement uses the final encoded, display-stretched composite.";
    txt(end+1) = "";
    txt(end+1) = "FULL FIGURE S11 CAPTION";
    caption = "Figure S11. Sensitivity to wheal and background ROI definition. " + ...
        "A) Mean within-participant gain in five-minute DeltaE for final SWIR over photography (pointwise 95% participant-bootstrap intervals). " + ...
        "B) Slope of final SWIR DeltaE per 10° ITA (pointwise 95% HC3 intervals). " + ...
        "C) Median Dice overlap with Reader 1 for the wheal and background ROIs; horizontal bars show the interquartile range. " + ...
        "Panels A and B show four human readers and four one-click model configurations. " + ...
        "Panel C uses Reader 1 as the reference for the other three readers and the four model configurations. " + ...
        "D) Paired DeltaE gain for each participant, ordered by ITA, for the four human readers and one-click SAM 2.1 on unencoded SWIR. " + ...
        "Gray vertical lines span the minimum to maximum of the four human-reader values for each participant; they do not represent confidence intervals. ";
    if all(M.Complete24) && HumanCheck.AllComplete24
        caption = caption + "Each ROI definition includes 24 participants. ";
    else
        txt(end+1) = "CHECK: The original 24-participant caption statement was omitted because complete denominators were not verified for every ROI definition.";
    end
    caption = caption + "The labels encoded and unencoded refer to the image used to generate the masks. " + ...
        "All SWIR contrast measurements use the final encoded, display-stretched composite. " + ...
        "Table S2C summarizes the separate wheal-boundary and background perturbations.";
    txt(end+1) = caption;
    txt(end+1) = "";
    txt(end+1) = "METHODS NOTES";
    txt(end+1) = "Use the requested input-rendering/click clarification to describe the rerun accurately. Do not infer unchanged prompts, stretch, or inference settings merely from similar statistics. Update runtime versions if they changed; a full environment-verification exercise is not a prerequisite for these manuscript edits.";
    if all(S.Status=="complete")
        txt(end+1) = "The completed Table S2B results come from the scorer, which verifies the frozen Reader 1 common paired-support policy while retaining each model’s mask geometry. This scored coverage policy is not an outstanding inference-protocol question.";
    else
        txt(end+1) = "Table S2B is not complete yet. Use the paired-ROC scorer and its coverage checks to resolve the missing or flagged results; no ROC value is inferred from nominal data.";
    end
    txt(end+1) = "Use the available scored values for the manuscript update, and do not add unsupported methods claims. This helper creates an update sheet; it does not modify a DOCX file.";
    txt = replace(txt,"DeltaE","ΔE");
    txt = replace(txt,"ΔE-ITA","ΔE–ITA");

    files = struct();
    files.ModelNumbers = fullfile(out,'model_numbers_for_manuscript.csv');
    files.ClaimChecks = fullfile(out,'model_claim_checks.csv');
    files.TableS2B = fullfile(out,'Table_S2B_model_updates.csv');
    files.OldNewTableS2B = "";
    files.Text = fullfile(out,'S11_SAM_manuscript_updates.txt');
    files.Markdown = fullfile(out,'S11_SAM_manuscript_updates.md');
    writetable(M,files.ModelNumbers); writetable(checks,files.ClaimChecks); writetable(S,files.TableS2B);
    if ~isempty(OldNew)
        files.OldNewTableS2B = string(fullfile(out,'Table_S2B_old_vs_new_display.csv'));
        writetable(OldNew,files.OldNewTableS2B);
    end
    write_utf8(files.Text,strjoin(txt,newline));
    md = txt; md(1) = "# " + md(1);
    headings = startsWith(md,"FIGURE S11 NUMBERS") | startsWith(md,"MAIN RESULTS") | ...
        startsWith(md,"MAIN DISCUSSION") | startsWith(md,"SUPPLEMENTARY ROI") | ...
        startsWith(md,"TABLE S2B") | startsWith(md,"DEFINITE PRESENTATION") | ...
        startsWith(md,"FULL FIGURE S11") | startsWith(md,"METHODS NOTES");
    md(headings) = "## " + md(headings);
    % Separate paragraphs retain ordinary copyable prose; no invented values.
    write_utf8(files.Markdown,strjoin(md,sprintf('\n\n')));
    Report = struct('Version',"sam_manuscript_updates_v1",'OutputRoot',string(out), ...
        'Files',files,'ProtocolStatus',protocolStatus,'ModelsComplete24',all(M.Complete24), ...
        'ModelsAll24Positive',allModelsPositive,'ModelsAllHC3IntervalsIncludeZero',allModelsSlopeZero, ...
        'AllEightDefinitionsPositive',allEightPositive,'AllEightHC3IntervalsIncludeZero',allEightSlopeZero, ...
        'TableS2BComplete',all(S.Status=="complete"),'HumanChecks',HumanCheck, ...
        'AllEvaluatedManuscriptClaimsSupported',all(checks.Status(checks.Method~="all_models")=="PASS"), ...
        'DOCXModified',false);
    write_utf8(fullfile(out,'manuscript_update_report.json'),jsonencode(Report,'PrettyPrint',true));
    fprintf('SAM manuscript update sheet: %s\n',files.Markdown);
    if ~Report.TableS2BComplete
        fprintf('Table S2B remains partly pending; paired-ROC values were not inferred from nominal scores.\n');
    end
end

function S=read_s2b(ModelReport,models,labels)
    numericFields={'N','SWIRAUC','SWIRAUCLo','SWIRAUCHi','PhotoAUC','PhotoAUCLo','PhotoAUCHi', ...
        'AUCGain','AUCGainLo','AUCGainHi','GroupDifference','GroupDifferenceLo','GroupDifferenceHi','NDarker','NLighter'};
    S=table(models,labels,'VariableNames',{'Method','Label'});
    for k=1:numel(numericFields), S.(numericFields{k})=nan(4,1); end
    S.Status=repmat("pending_paired_ROC_and_group_results",4,1);
    S.AUCGainClaimStatus=repmat("PENDING",4,1); S.GroupClaimStatus=repmat("PENDING",4,1);
    if ~isfield(ModelReport,'TableS2B') || isempty(ModelReport.TableS2B), return; end
    T=ModelReport.TableS2B;
    assert(istable(T),'swir:SAMManuscriptTable','ModelReport.TableS2B must be a table.');
    require_columns(T,[{'Method'},numericFields],'ModelReport.TableS2B');
    T.Method=string(T.Method);
    for k=1:numel(numericFields), T.(numericFields{k})=numeric_column(T.(numericFields{k})); end
    for k=1:4
        hit=find(T.Method==models(k));
        assert(numel(hit)<=1,'swir:SAMManuscriptDuplicate','Duplicate Table S2B row for %s.',char(models(k)));
        if isempty(hit),continue;end
        for j=1:numel(numericFields),S.(numericFields{j})(k)=T.(numericFields{j})(hit);end
        aucFinite=all(isfinite([S.SWIRAUC(k),S.SWIRAUCLo(k),S.SWIRAUCHi(k), ...
            S.PhotoAUC(k),S.PhotoAUCLo(k),S.PhotoAUCHi(k),S.AUCGain(k),S.AUCGainLo(k),S.AUCGainHi(k)]));
        groupFinite=all(isfinite([S.GroupDifference(k),S.GroupDifferenceLo(k),S.GroupDifferenceHi(k)]));
        aucValid=valid_interval(S.SWIRAUC(k),S.SWIRAUCLo(k),S.SWIRAUCHi(k)) && ...
            valid_interval(S.PhotoAUC(k),S.PhotoAUCLo(k),S.PhotoAUCHi(k)) && ...
            valid_interval(S.AUCGain(k),S.AUCGainLo(k),S.AUCGainHi(k)) && S.N(k)==24 && ...
            all([S.SWIRAUCLo(k),S.PhotoAUCLo(k)]>=0) && ...
            all([S.SWIRAUCHi(k),S.PhotoAUCHi(k)]<=1) && ...
            abs(S.AUCGain(k)-(S.SWIRAUC(k)-S.PhotoAUC(k)))<=1e-8;
        groupValid=valid_interval(S.GroupDifference(k),S.GroupDifferenceLo(k),S.GroupDifferenceHi(k)) && S.NDarker(k)==12 && S.NLighter(k)==12;
        if aucFinite
            S.AUCGainClaimStatus(k)=pass_check(aucValid && S.AUCGainLo(k)>0);
        end
        if groupFinite
            S.GroupClaimStatus(k)=pass_check(groupValid && S.GroupDifferenceLo(k)<=0 && S.GroupDifferenceHi(k)>=0);
        end
        if aucFinite && groupFinite && aucValid && groupValid,S.Status(k)="complete";
        elseif aucFinite || groupFinite,S.Status(k)="partial_or_check";end
    end
end

function H=evaluate_humans(Q,D,humans,expectedSubjects)
    positive=false(4,1); slopeZero=false(4,1); completeByReader=false(4,1);
    for k=1:4
        q=find(Q.Method==humans(k)); d=D(D.Method==humans(k),:);
        if numel(q)~=1,continue;end
        complete=height(d)==24 && Q.N(q)==24 && numel(unique(d.Subject))==24 && ...
            isequal(sort(d.Subject),sort(expectedSubjects));
        finite=all(isfinite(d.Gain)) && all(isfinite(d.ITA));
        completeByReader(k)=complete && finite;
        positive(k)=complete && finite && all(d.Gain>0);
        slopeZero(k)=complete && finite && valid_interval(Q.Slope(q),Q.SlopeLo(q),Q.SlopeHi(q)) && ...
            Q.SlopeLo(q)<=0 && Q.SlopeHi(q)>=0;
    end
    H=struct('All24Positive',all(positive),'AllHC3IncludeZero',all(slopeZero), ...
        'AllComplete24',all(completeByReader),'Complete24ByReader',completeByReader', ...
        'PositiveByReader',positive','HC3IncludesZeroByReader',slopeZero');
end

function T=compare_previous_s2b(ModelReport,S,models,labels)
% Compare only the displayed old numbers; never infer old unrounded values.
    names={'Method','Label','Metric','DocumentLocation','OldDisplay','NewDisplay','DisplayComparison'};
    T=table(strings(0,1),strings(0,1),strings(0,1),strings(0,1),strings(0,1),strings(0,1),strings(0,1), ...
        'VariableNames',names);
    if ~isfield(ModelReport,'PreviousManuscriptValuesFile'), return; end
    source=string(ModelReport.PreviousManuscriptValuesFile);
    if isempty(source) || all(strlength(source)==0), return; end
    assert(isscalar(source) && isfile(source),'swir:SAMManuscriptPrevious', ...
        'PreviousManuscriptValuesFile must name the audited old Table S2B CSV.');
    Old=readtable(char(source),'FileType','text','Delimiter',',','Encoding','UTF-8', ...
        'TextType','string','VariableNamingRule','preserve');
    headers={'Model configuration','SWIR AUC','Photography AUC', ...
        'SWIR−photography AUC gain','Darker−lighter SWIR ΔE'};
    require_columns(Old,headers,'Previous manuscript Table S2B');
    oldLabels=string(Old.(headers{1}));
    assert(height(Old)==4 && numel(unique(oldLabels))==4 && ...
        isequal(sort(oldLabels),sort(labels)),'swir:SAMManuscriptPreviousLabels', ...
        'The old manuscript table must contain the four expected model labels exactly once.');
    metrics=["SWIR AUC";"Photography AUC";"SWIR−photography AUC gain";"Darker−lighter SWIR ΔE"];
    fieldsets={{'SWIRAUC','SWIRAUCLo','SWIRAUCHi'}, ...
        {'PhotoAUC','PhotoAUCLo','PhotoAUCHi'}, ...
        {'AUCGain','AUCGainLo','AUCGainHi'}, ...
        {'GroupDifference','GroupDifferenceLo','GroupDifferenceHi'}};
    for k=1:4
        oldRow=find(oldLabels==labels(k));
        for j=1:4
            oldDisplay=string(Old{oldRow,headers(j+1)});
            f=fieldsets{j}; digits=3; if j==4,digits=2;end
            newDisplay=string(format_interval(S.(f{1})(k),S.(f{2})(k),S.(f{3})(k),digits));
            if newDisplay=="PENDING"
                status="pending_new_value";
            elseif normalize_display(oldDisplay)==normalize_display(newDisplay)
                status="same_at_manuscript_precision";
            else
                status="changed_at_manuscript_precision";
            end
            location=string(sprintf('Supplement T03R%03dC%02dP01 (Table S2B)',k+2,j+1));
            T(end+1,:)={models(k),labels(k),metrics(j),location,oldDisplay,newDisplay,status};
        end
    end
end

function s=normalize_display(s)
    s=regexprep(replace(strtrim(string(s)),"−","-"),'\s+','');
end

function require_columns(T,names,context)
    absent=setdiff(names,T.Properties.VariableNames);
    assert(isempty(absent),'swir:SAMManuscriptColumns','%s missing columns: %s.', ...
        context,strjoin(absent,', '));
end
function x=numeric_column(x)
    if isnumeric(x)||islogical(x),x=double(x);else,x=str2double(string(x));end
    x=x(:);
end
function tf=valid_interval(m,l,h)
    tf=all(isfinite([m,l,h])) && l<=m && m<=h;
end
function s=pass_check(tf)
    if tf,s="PASS";else,s="CHECK";end
end
function T=add_check(T,loc,method,claim,status,detail)
    T(end+1,:)={string(loc),string(method),string(claim),string(status),string(detail)};
end
function s=format_interval(m,l,h,digits)
    if ~all(isfinite([m,l,h])),s='PENDING';return;end
    f=sprintf('%%.%df [%%.%df, %%.%df]',digits,digits,digits);
    s=sprintf(f,m,l,h);
end
function write_utf8(path,content)
    fid=fopen(path,'w','n','UTF-8');
    assert(fid~=-1,'swir:SAMManuscriptWrite','Could not open %s.',path);
    cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
    fprintf(fid,'%s\n',char(content));
end
