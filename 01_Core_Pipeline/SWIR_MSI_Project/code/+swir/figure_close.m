function figure_close(f)
%FIGURE_CLOSE Idempotent cleanup for both failed and successful exports.
if isgraphics(f,'figure'),close(f);end
end
