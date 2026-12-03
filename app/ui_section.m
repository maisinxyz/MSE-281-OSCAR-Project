function sec = ui_section(parent, row, title, open)
%UI_SECTION  Collapsible card ("accordion" section) inside a column uigridlayout (display only).
%   sec = ui_section(parent, row, title, open)
%     parent  uigridlayout with one column; the card goes in row `row` and this function manages
%             parent.RowHeight{row} (pixel height of the card, 0 when the section is hidden)
%     title   header text; the header is a ▾ / ▸ button that opens and closes the card
%     open    true = start open
%   sec fields (function handles share this call's workspace):
%     sec.addRow(height, columnWidths)  -> rg   add a content row (a 1-row uigridlayout) and return it
%     sec.showRow(i, tf)                show / hide content row i (hidden rows take no space)
%     sec.setOpen(tf), sec.isOpen()     open / close the card
%     sec.setShown(tf)                  show / hide the whole card (for options that do not apply)
%     sec.panel, sec.header, sec.body   graphics handles
%   Heights are explicit pixels, so hidden rows and closed cards leave no gaps. Each card carries its own
%   10 px gap below it, so give the parent grid RowSpacing 0 (hidden cards then take no space at all).

S = ui_style();
HEAD = 30; PAD = [10 6 10 8]; GAP = 10;
heights = zeros(1, 0); shown = false(1, 0); rows = {};
isShown = true;
if nargin < 4, open = true; end

bg = S.page;
try bg = parent.BackgroundColor; catch, end
wrap = uigridlayout(parent, [1 1], 'Padding', [0 GAP 0 0], 'BackgroundColor', bg);   % gap below the card
wrap.Layout.Row = row; wrap.Layout.Column = 1;
panel = uipanel(wrap);
ui_style('card', panel);
g = uigridlayout(panel, [2 1], 'RowHeight', {HEAD, 0}, 'ColumnWidth', {'1x'}, 'Padding', PAD, ...
    'RowSpacing', 2, 'BackgroundColor', S.card);
hdr = uibutton(g, 'Text', '', 'HorizontalAlignment', 'left', 'FontWeight', 'bold', 'FontSize', S.fontM, ...
    'BackgroundColor', S.card, 'FontColor', S.ink, 'ButtonPushedFcn', @(~, ~) toggle(), ...
    'Tooltip', 'Click to show or hide this section');
hdr.Layout.Row = 1;
body = uigridlayout(g, [1 1], 'RowHeight', {0}, 'ColumnWidth', {'1x'}, 'Padding', 0, 'RowSpacing', 0, ...
    'BackgroundColor', S.card);
body.Layout.Row = 2;

sec = struct('panel', panel, 'header', hdr, 'body', body, 'addRow', @addRow, 'showRow', @showRow, ...
    'setOpen', @setOpen, 'isOpen', @isOpen, 'setShown', @setShown);
relayout();

    function rg = addRow(h, cols)
        if nargin < 2, cols = {'1x'}; end
        heights(end + 1) = h;
        shown(end + 1) = true;
        n = numel(heights);
        body.RowHeight = num2cell(heights);
        rg = uigridlayout(body, [1 numel(cols)], 'ColumnWidth', cols, 'RowHeight', {'1x'}, ...
            'Padding', [0 3 0 3], 'ColumnSpacing', 8, 'BackgroundColor', S.card);
        rg.Layout.Row = n; rg.Layout.Column = 1;
        rows{n} = rg;
        relayout();
    end

    function showRow(i, tf)
        shown(i) = logical(tf);
        rows{i}.Visible = matlab.lang.OnOffSwitchState(tf);
        relayout();
    end

    function setOpen(tf)
        open = logical(tf);
        relayout();
    end

    function toggle()
        setOpen(~open);              % a nested function reads the live value (an anonymous one would not)
    end

    function tf = isOpen()
        tf = open;
    end

    function setShown(tf)
        isShown = logical(tf);
        relayout();
    end

    function relayout()
        if open, arrow = '▾'; else, arrow = '▸'; end
        hdr.Text = sprintf('%s  %s', arrow, title);
        h = heights .* shown;
        if ~isempty(h), body.RowHeight = num2cell(h); end
        bodyH = sum(h);
        body.Visible = matlab.lang.OnOffSwitchState(open && bodyH > 0);
        if open && bodyH > 0
            g.RowHeight = {HEAD, bodyH};
            total = HEAD + 2 + bodyH + PAD(2) + PAD(4) + 4 + GAP;
        else
            g.RowHeight = {HEAD, 0};
            total = HEAD + PAD(2) + PAD(4) + 4 + GAP;
        end
        wrap.Visible = matlab.lang.OnOffSwitchState(isShown);
        if isShown
            parent.RowHeight{row} = total;
        else
            parent.RowHeight{row} = 0;
        end
    end
end
