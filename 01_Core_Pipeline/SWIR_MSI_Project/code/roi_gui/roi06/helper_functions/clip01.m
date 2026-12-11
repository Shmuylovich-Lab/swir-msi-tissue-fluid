function J = clip01(I)
%CLIP01 Clip numeric image to [0, 1].

    J = min(max(I, 0), 1);
end