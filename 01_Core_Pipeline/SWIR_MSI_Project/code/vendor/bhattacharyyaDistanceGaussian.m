function [DB, info] = bhattacharyyaDistanceGaussian(X1, X2, lambdaOverride)
%BHATTACHARYYADISTANCEGAUSSIAN Gaussian BD with coherent marginal diagnostics.
%
% Existing use remains valid:
%   DB = bhattacharyyaDistanceGaussian(X1, X2)
%
% Recommended joint/component comparison:
%   [DB_RGB, info] = bhattacharyyaDistanceGaussian(lesionRGB, backgroundRGB);
%   BD_R_G_B = info.SingleChannelBD;
%
% Observations are rows; features are columns. Vectors are treated as 1D.
% Complete finite rows are retained. Covariances use normalization by N.
%
% The default ridge rule is retained from the previous implementation:
%   lambda = max(1e-12, 1e-6 * trace((S1+S2)/2) / d)
% with the previous fallback scale of 1 when all variances are zero.
%
% IMPORTANT: info.SingleChannelBD uses the marginals of THIS regularized
% model. Do not independently recompute the ridge from each scalar channel
% when comparing those channels with this joint result.
%
% Optional third argument: an explicitly shared nonnegative ridge variance.
% This is a variance in the input's squared units, not a standard deviation.
% A zero override requires positive-definite empirical covariances.
%
% No data are jittered. No BD is forced above a component result. Invalid
% covariance factorizations raise an error instead of replacing eigenvalues.

    if nargin < 3
        lambdaOverride = [];
    end

    validateattributes(X1, {'numeric','logical'}, ...
        {'real','2d'}, mfilename, 'X1');

    validateattributes(X2, {'numeric','logical'}, ...
        {'real','2d'}, mfilename, 'X2');

    X1 = double(X1);
    X2 = double(X2);

    if isvector(X1)
        X1 = X1(:);
    end

    if isvector(X2)
        X2 = X2(:);
    end

    if size(X1,2) ~= size(X2,2) || size(X1,2) < 1
        error('Ablation:BDDimensions', ...
            'X1 and X2 must have the same positive number of feature columns.');
    end

    if ~isempty(lambdaOverride)
        validateattributes(lambdaOverride, {'numeric'}, ...
            {'real','scalar','finite','nonnegative'}, ...
            mfilename, 'lambdaOverride');
    end

    d = size(X1,2);

    nInput1 = size(X1,1);
    nInput2 = size(X2,1);

    % Use complete finite feature vectors.
    X1 = X1(all(isfinite(X1),2),:);
    X2 = X2(all(isfinite(X2),2),:);

    info = struct();

    info.Valid = false;
    info.ModelDimension = d;

    info.N1 = size(X1,1);
    info.N2 = size(X2,1);

    info.DroppedRows1 = nInput1 - info.N1;
    info.DroppedRows2 = nInput2 - info.N2;

    info.RegularizationVariance = NaN;

    info.MeanTerm = NaN;
    info.CovarianceTerm = NaN;

    info.SingleChannelBD = nan(d,1);
    info.SingleChannelMeanTerm = nan(d,1);
    info.SingleChannelCovarianceTerm = nan(d,1);

    info.JointMinusBestSingle = NaN;

    if info.N1 < 2 || info.N2 < 2
        DB = NaN;
        return
    end

    %% Estimate one joint Gaussian model per ROI

    mu1 = mean(X1,1);
    mu2 = mean(X2,1);

    S1 = reshape(cov(X1,1), d,d);
    S2 = reshape(cov(X2,1), d,d);

    S1 = (S1 + S1')/2;
    S2 = (S2 + S2')/2;

    if any(~isfinite(S1(:))) || any(~isfinite(S2(:)))
        error('Ablation:BDCovariance', ...
            'Covariance calculation is nonfinite.');
    end

    %% Choose one regularization variance for the joint model

    if isempty(lambdaOverride)

        scaleVal = trace((S1+S2)/2)/d;

        if scaleVal <= 0
            scaleVal = 1;
        end

        lambda = max(1e-12, 1e-6*scaleVal);

    else

        lambda = double(lambdaOverride);

    end

    S1r = S1 + lambda*eye(d);
    S2r = S2 + lambda*eye(d);

    %% Joint distance

    [DB, meanTerm, covTerm] = localGaussianBD( ...
        mu1, mu2, S1r, S2r);

    %% Component distances from the SAME regularized model
    %
    % Each component uses the parent model's mean and diagonal variance.
    % No new per-channel lambda is calculated.

    for ch = 1:d

        [info.SingleChannelBD(ch), ...
         info.SingleChannelMeanTerm(ch), ...
         info.SingleChannelCovarianceTerm(ch)] = localGaussianBD( ...
            mu1(ch), ...
            mu2(ch), ...
            S1r(ch,ch), ...
            S2r(ch,ch));

    end

    %% Diagnostics

    info.RegularizationVariance = lambda;

    info.Mean1 = mu1;
    info.Mean2 = mu2;

    info.Covariance1 = S1;
    info.Covariance2 = S2;

    info.RegularizedCovariance1 = S1r;
    info.RegularizedCovariance2 = S2r;

    info.MeanTerm = meanTerm;
    info.CovarianceTerm = covTerm;

    info.VarianceAtOrBelowRidge1 = diag(S1) <= lambda;
    info.VarianceAtOrBelowRidge2 = diag(S2) <= lambda;

    info.JointMinusBestSingle = DB - max(info.SingleChannelBD);

    % Diagnostic only: fail on a substantive inconsistency.
    % Do NOT modify DB to force agreement.
    tol = 1e-8 * max([1; abs(DB); abs(info.SingleChannelBD)]);

    if info.JointMinusBestSingle < -tol
        error('Ablation:BDMarginalConsistency', ...
            'Joint BD %.12g is below a coherent component BD %.12g.', ...
            DB, max(info.SingleChannelBD));
    end

    info.Valid = true;
end

function [DB, meanTerm, covTerm] = localGaussianBD(mu1,mu2,S1,S2)
% Evaluate Gaussian BD using supplied positive-definite covariance matrices.

    A = (S1+S1')/2;
    B = (S2+S2')/2;
    M = (A+B)/2;

    [R1,p1] = chol(A);
    [R2,p2] = chol(B);
    [RM,pm] = chol(M);

    if p1 ~= 0 || p2 ~= 0 || pm ~= 0
        error('Ablation:BDCholesky', ...
            ['Covariance is not positive definite under the supplied ridge. ' ...
             'Inspect the inputs/regularization; no eigenvalues were replaced.']);
    end

    delta = mu1(:)-mu2(:);

    % For M = RM' * RM:
    % delta' * inv(M) * delta = norm(RM' \ delta)^2.
    z = RM' \ delta;

    meanTerm = 0.125*(z'*z);

    logdet1 = 2*sum(log(diag(R1)));
    logdet2 = 2*sum(log(diag(R2)));
    logdetM = 2*sum(log(diag(RM)));

    covTerm = 0.5*(logdetM - 0.5*(logdet1+logdet2));

    tol = 1e-10*max([ ...
        1, abs(logdetM), abs(logdet1), abs(logdet2)]);

    if covTerm < -tol
        error('Ablation:BDNegativeTerm', ...
            'Unexpected negative covariance contribution: %.12g.', covTerm);
    end

    if covTerm < 0
        covTerm = 0;  % Numerical roundoff only.
    end

    DB = meanTerm + covTerm;

    if ~isfinite(DB)
        error('Ablation:BDNonfinite', ...
            'Gaussian BD calculation is nonfinite.');
    end
end