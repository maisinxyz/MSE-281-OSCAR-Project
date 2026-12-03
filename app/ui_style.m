function out = ui_style(what, varargin)
%UI_STYLE  The app's one look: colours, font sizes and small styling helpers (display only, no physics).
%   S = ui_style()                       struct of colours (RGB 0-1) and font sizes used by every tab
%   ui_style('axes', ax)                 white plot area, light grid, muted axes, no toolbar clutter
%   ui_style('card', panel)              white card with a thin light border
%   ui_style('primary', button)          filled accent button (the one main action on a screen)
%   ui_style('secondary', button)        plain outlined button
%   lbl = ui_style('label', parent, txt, Name, Value, ...)   uilabel with the HTML interpreter, so labels can
%                                        show subscripts (x<sub>0</sub>) and italics (<i>x</i>)
%   lbl = ui_style('hint', parent, txt)  small muted one-line help text
%   Colours follow a light, low-contrast-chrome / high-contrast-content scheme: grey page, white cards,
%   one blue accent for actions and the model line, orange for the cart.

S.page    = hex('#F3F5F8');   % window / tab background
S.card    = hex('#FFFFFF');   % panels
S.line    = hex('#DCE2E8');   % borders, grid
S.ink     = hex('#1E2933');   % main text
S.muted   = hex('#66727F');   % secondary text, units
S.accent  = hex('#2563EB');   % primary buttons, model trace
S.accentSoft = hex('#E8EFFD');
S.good    = hex('#1B8A5A');
S.warn    = hex('#B45309');
S.warnSoft = hex('#FFF4E0');
S.cart    = hex('#F08A24');   % cart body
S.cartEdge = hex('#B85F0E');
S.steel   = hex('#4A5866');   % springs, rods
S.ground  = hex('#8E9AA6');
S.groundSoft = hex('#E6EAEE');
S.data    = hex('#D9480F');   % measured / TA data markers
S.held    = hex('#9AA5B1');   % held runs
S.fontS = 11; S.fontM = 13; S.fontL = 16; S.fontXL = 22;
S.font = 'Helvetica';

if nargin == 0
    out = S;
    return
end
switch what
    case 'axes'
        ax = varargin{1};
        set(ax, 'Color', S.card, 'XColor', S.muted, 'YColor', S.muted, 'GridColor', S.line, ...
            'GridAlpha', 1, 'FontSize', S.fontS, 'Box', 'off', 'TickDir', 'out');
        try ax.Toolbar.Visible = 'off'; catch, end
        try ax.Title.Color = S.ink; ax.Title.FontWeight = 'normal'; catch, end
        grid(ax, 'on');
        out = ax;
    case 'card'
        pnl = varargin{1};
        pnl.BackgroundColor = S.card;
        pnl.BorderType = 'line';
        try pnl.BorderColor = S.line; catch, end
        try pnl.BorderWidth = 1; catch, end
        out = pnl;
    case 'primary'
        b = varargin{1};
        set(b, 'BackgroundColor', S.accent, 'FontColor', [1 1 1], 'FontWeight', 'bold', 'FontSize', S.fontM);
        out = b;
    case 'secondary'
        b = varargin{1};
        set(b, 'BackgroundColor', S.card, 'FontColor', S.ink, 'FontSize', S.fontM);
        out = b;
    case 'label'
        out = uilabel(varargin{1}, 'Text', varargin{2}, 'Interpreter', 'html', 'FontColor', S.ink, ...
            'FontSize', S.fontM, varargin{3:end});
    case 'hint'
        out = uilabel(varargin{1}, 'Text', varargin{2}, 'FontColor', S.muted, 'FontSize', S.fontS, ...
            'WordWrap', 'on', varargin{3:end});
    otherwise
        error('ui_style:unknown', 'Unknown style "%s".', what);
end
end

function c = hex(h)
c = sscanf(h(2:end), '%2x%2x%2x')' / 255;
end
