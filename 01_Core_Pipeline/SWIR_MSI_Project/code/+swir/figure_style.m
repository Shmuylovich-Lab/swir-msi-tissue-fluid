function S = figure_style()
%FIGURE_STYLE One condition registry and palette for every paper figure.
S.Names = ["iPhone_RGB";"Raw_VISNIR_noStretch";"Raw_VISNIR_historicalStretch"; ...
    "Raw_SWIR_noStretch";"Raw_SWIR_historicalStretch";"Encoded_VISNIR_noStretch"; ...
    "Encoded_VISNIR_historicalStretch";"Encoded_SWIR_noStretch";"Encoded_SWIR_historicalStretch"];
S.Labels = ["Photography";"VIS/NIR raw, no stretch";"VIS/NIR raw, stretched"; ...
    "SWIR raw, no stretch";"SWIR raw, stretched";"VIS/NIR encoded, no stretch"; ...
    "VIS/NIR encoded, stretched";"SWIR encoded, no stretch";"SWIR encoded, stretched"];
S.ShortLabels = ["Photo";"VIS raw −";"VIS raw +";"SWIR raw −";"SWIR raw +"; ...
    "VIS enc −";"VIS enc +";"SWIR enc −";"SWIR enc +"];
S.Purple=[120 54 148]/255; S.Orange=[197 106 12]/255; S.Slate=[83 96 111]/255;
S.Ink=[34 43 52]/255; S.Grid=[228 232 236]/255;
S.Colors=[S.Slate;S.Orange;S.Orange;S.Purple;S.Purple;S.Orange;S.Orange;S.Purple;S.Purple];
S.ComponentColors=[S.Purple;177 82 78;0 131 115;36 106 165];
S.ComponentColors(2:4,:)=S.ComponentColors(2:4,:)/255;
S.Final="Encoded_SWIR_historicalStretch"; S.Photo="iPhone_RGB";
S.BDMetrics=["BhattacharyyaRGB";"BD_R";"BD_G";"BD_B"];
S.BDLabels=["Joint RGB";"Red component";"Green component";"Blue component"];
end
