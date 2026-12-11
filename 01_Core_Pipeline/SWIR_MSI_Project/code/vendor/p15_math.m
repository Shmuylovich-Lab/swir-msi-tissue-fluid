function varargout=p15_math(action,varargin)
%P15_MATH Subject-level statistics. Pixel counts never define cohort sample size.
    switch action
        case 'paired',varargout{1}=paired(varargin{:});
        case 'describe',varargout{1}=describe(varargin{:});
        case 'slope',varargout{1}=slope(varargin{:});
        case 'welch',varargout{1}=welch(varargin{:});
        case 'holm'
            p=varargin{1};q=nan(size(p));valid=find(isfinite(p));[x,j]=sort(p(valid));
            if ~isempty(valid)
                weights=(numel(p)-(0:numel(x)-1))';q(valid(j))=min(1,cummax(x(:).*weights));
            end
            varargout{1}=q;
        case 'roc',[varargout{1:nargout}]=roc(varargin{:});
        case 'auc',varargout{1}=auc(varargin{:});
        case 'icc',varargout{1}=icc(varargin{:});
        otherwise,error('p15:Math','Unknown statistic %s.',action);
    end
end
function S=welch(a,b,O)
    a=a(isfinite(a));b=b(isfinite(b));a=a(:);b=b(:);na=numel(a);nb=numel(b);
    S=struct('N_A',na,'N_B',nb,'MeanDifference_AminusB',NaN,'WelchDF',NaN,'CIL',NaN,'CIU',NaN, ...
        'WelchP',NaN,'RankSumP',NaN,'HedgesG',NaN,'HedgesGCIL',NaN,'HedgesGCIU',NaN, ...
        'BootstrapMeanCIL',NaN,'BootstrapMeanCIU',NaN,'MedianDifference_AminusB',NaN,'MedianCIL',NaN,'MedianCIU',NaN);
    if min(na,nb)<2,return;end
    difference=mean(a)-mean(b);va=var(a)/na;vb=var(b)/nb;se=sqrt(va+vb);
    df=(va+vb)^2/(va^2/(na-1)+vb^2/(nb-1));if ~isfinite(df),df=na+nb-2;end
    S.MeanDifference_AminusB=difference;S.WelchDF=df;S.CIL=difference-tinv(.975,df)*se;S.CIU=difference+tinv(.975,df)*se;
    S.WelchP=pvalue(difference,se,df);S.RankSumP=ranksum(a,b);S.HedgesG=hedges(a,b);
    S.MedianDifference_AminusB=median(a)-median(b);rs=RandStream('mt19937ar','Seed',O.Seed);values=nan(O.nBoot,3);
    for j=1:O.nBoot
        x=a(randi(rs,na,na,1));y=b(randi(rs,nb,nb,1));values(j,:)=[mean(x)-mean(y),median(x)-median(y),hedges(x,y)];
    end
    q=prctile(values(:,1:2),[2.5 97.5],1);S.BootstrapMeanCIL=q(1,1);S.BootstrapMeanCIU=q(2,1);S.MedianCIL=q(1,2);S.MedianCIU=q(2,2);
    g=values(isfinite(values(:,3)),3);if ~isempty(g),q=prctile(g,[2.5 97.5]);S.HedgesGCIL=q(1);S.HedgesGCIU=q(2);end
end
function g=hedges(a,b)
    df=numel(a)+numel(b)-2;s=sqrt(((numel(a)-1)*var(a)+(numel(b)-1)*var(b))/df);
    if s==0,g=NaN;else,g=(1-3/(4*df-1))*(mean(a)-mean(b))/s;end
end
function S=describe(x,O)
    x=x(isfinite(x));x=x(:);n=numel(x);S=struct('N',n,'Mean',NaN,'SD',NaN,'MeanCIL',NaN,'MeanCIU',NaN, ...
        'Median',NaN,'MedianCIL',NaN,'MedianCIU',NaN,'BootstrapMeanCIL',NaN,'BootstrapMeanCIU',NaN, ...
        'BootstrapMeanIntervalDegenerate',false);
    if n==0,return;end
    S.Mean=mean(x);S.SD=std(x);S.Median=median(x);
    if n<2,return;end
    d=tinv(.975,n-1)*S.SD/sqrt(n);S.MeanCIL=S.Mean-d;S.MeanCIU=S.Mean+d;
    rs=RandStream('mt19937ar','Seed',O.Seed);b=zeros(O.nBoot,1);bm=b;
    for j=1:O.nBoot,z=x(randi(rs,n,n,1));b(j)=median(z);bm(j)=mean(z);end
    q=prctile(b,[2.5 97.5]);S.MedianCIL=q(1);S.MedianCIU=q(2);
    q=prctile(bm,[2.5 97.5]);S.BootstrapMeanCIL=q(1);S.BootstrapMeanCIU=q(2);S.BootstrapMeanIntervalDegenerate=q(1)==q(2);
end
function S=paired(a,b,O)
    use=isfinite(a)&isfinite(b);d=a(use)-b(use);d=d(:);n=numel(d);
    S=struct('N',n,'MeanDifference',NaN,'SDDifference',NaN,'MeanCIL',NaN,'MeanCIU',NaN, ...
        'BootstrapMeanCIL',NaN,'BootstrapMeanCIU',NaN,'MedianDifference',NaN, ...
        'MedianCIL',NaN,'MedianCIU',NaN,'EffectSizeDz',NaN,'PairedT_P',NaN,'SignedRank_P',NaN, ...
        'PositiveCount',sum(d>0),'NegativeCount',sum(d<0),'TieCount',sum(d==0));
    if n==0,return;end
    S.MeanDifference=mean(d);S.SDDifference=std(d);S.MedianDifference=median(d);
    if n<2,return;end
    se=std(d)/sqrt(n);q=tinv(.975,n-1);S.MeanCIL=mean(d)-q*se;S.MeanCIU=mean(d)+q*se;
    if se>0,S.PairedT_P=2*tcdf(-abs(mean(d)/se),n-1);S.EffectSizeDz=mean(d)/std(d);
    elseif mean(d)==0,S.PairedT_P=1;else,S.PairedT_P=0;S.EffectSizeDz=sign(mean(d))*Inf;end
    if all(d==0),S.SignedRank_P=1;else,S.SignedRank_P=signrank(d);end
    rs=RandStream('mt19937ar','Seed',O.Seed);bm=zeros(O.nBoot,1);bd=bm;
    for j=1:O.nBoot,z=d(randi(rs,n,n,1));bm(j)=mean(z);bd(j)=median(z);end
    q=prctile(bm,[2.5 97.5]);S.BootstrapMeanCIL=q(1);S.BootstrapMeanCIU=q(2);
    q=prctile(bd,[2.5 97.5]);S.MedianCIL=q(1);S.MedianCIU=q(2);
end
function S=slope(ita,y,O)
    valid=isfinite(ita)&isfinite(y);x=ita(valid)/10;y=y(valid);x=x(:);y=y(:);n=numel(y);
    S=struct('N',n,'SlopePer10ITA',NaN,'ClassicCIL',NaN,'ClassicCIU',NaN,'ClassicP',NaN, ...
        'HC3CIL',NaN,'HC3CIU',NaN,'HC3P',NaN,'BootstrapCIL',NaN,'BootstrapCIU',NaN, ...
        'SpearmanRho',NaN,'SpearmanP',NaN);
    if n<4||numel(unique(x))<2,return;end
    X=[ones(n,1),x-mean(x)];beta=X\y;res=y-X*beta;Q=pinv(X'*X);h=sum((X*Q).*X,2);
    V=Q*(X'*(X.*(res./max(1-h,eps)).^2))*Q;se=sqrt(max(V(2,2),0));
    classic=sqrt(max((sum(res.^2)/(n-2))*Q(2,2),0));q=tinv(.975,n-2);S.SlopePer10ITA=beta(2);
    S.ClassicCIL=beta(2)-q*classic;S.ClassicCIU=beta(2)+q*classic;S.ClassicP=pvalue(beta(2),classic,n-2);
    S.HC3CIL=beta(2)-q*se;S.HC3CIU=beta(2)+q*se;S.HC3P=pvalue(beta(2),se,n-2);
    [S.SpearmanRho,S.SpearmanP]=corr(x,y,'Type','Spearman');
    rs=RandStream('mt19937ar','Seed',O.Seed);b=nan(O.nBoot,1);
    for j=1:O.nBoot,k=randi(rs,n,n,1);if numel(unique(x(k)))>1,z=[ones(n,1),x(k)-mean(x(k))]\y(k);b(j)=z(2);end;end
    ci=prctile(b(isfinite(b)),[2.5 97.5]);S.BootstrapCIL=ci(1);S.BootstrapCIU=ci(2);
end
function p=pvalue(b,se,df)
    if se>0,p=2*tcdf(-abs(b/se),df);elseif b==0,p=1;else,p=0;end
end
function value=auc(pre,post)
    pre=pre(:);post=post(:);assert(~isempty(pre)&&~isempty(post)&&all(isfinite([pre;post])));
    difference=post-pre';value=mean(double(difference(:)>0)+.5*double(difference(:)==0));
end
function [S,C]=roc(pre,post,O)
    valid=isfinite(pre)&isfinite(post);pre=pre(valid);post=post(valid);pre=pre(:);post=post(:);n=numel(pre);
    assert(n>=4,'p15:ROC','At least four complete subject pairs required.');
    [threshold,se,sp]=curve(pre,post);C=table(threshold,1-sp,se,sp,'VariableNames',{'Threshold','FPR','Sensitivity','Specificity'});
    S=struct('NSubjects',n,'NPre',n,'NPost',n,'AUC',auc(pre,post),'AUCCIL',NaN,'AUCCIU',NaN, ...
        'BootstrapAUCIntervalDegenerate',false,'ScoreDirection',"higher is post; never flipped", ...
        'CIMethod',"participant-pair percentile bootstrap");
    rs=RandStream('mt19937ar','Seed',O.Seed);b=zeros(O.nBoot,1);
    for j=1:O.nBoot
        k=randi(rs,n,n,1);b(j)=auc(pre(k),post(k));
    end
    q=prctile(b,[2.5 97.5]);S.AUCCIL=q(1);S.AUCCIU=q(2);S.BootstrapAUCIntervalDegenerate=q(1)==q(2);
end
function [threshold,se,sp]=curve(pre,post)
    threshold=[-Inf;unique([pre(:);post(:)]);Inf];
    se=mean(post(:)'>=threshold,2);sp=mean(pre(:)'<threshold,2);
end
function S=icc(Y,O)
    Y=Y(all(isfinite(Y),2),:);[n,k]=size(Y);[a,c]=iccValue(Y);
    S=struct('NSubjects',n,'NReaders',k,'ICC_A1',a,'ICC_A1_CIL',NaN,'ICC_A1_CIU',NaN,'ICC_C1',c);
    if n<3,return;end
    rs=RandStream('mt19937ar','Seed',O.Seed);b=nan(O.nBoot,1);
    for j=1:O.nBoot,b(j)=iccValue(Y(randi(rs,n,n,1),:));end
    q=prctile(b(isfinite(b)),[2.5 97.5]);if ~isempty(q),S.ICC_A1_CIL=q(1);S.ICC_A1_CIU=q(2);end
end
function [a,c]=iccValue(Y)
    [n,k]=size(Y);a=NaN;c=NaN;if n<2||k<2,return;end
    grand=mean(Y(:));rows=mean(Y,2);cols=mean(Y,1);
    MSR=k*sum((rows-grand).^2)/(n-1);MSC=n*sum((cols-grand).^2)/(k-1);
    E=Y-rows-cols+grand;MSE=sum(E(:).^2)/((n-1)*(k-1));
    a=(MSR-MSE)/(MSR+(k-1)*MSE+k*(MSC-MSE)/n);c=(MSR-MSE)/(MSR+(k-1)*MSE);
end
