function h = draw_oscar(ax, h, x_m, ym_m, engaged, scale)
%DRAW_OSCAR  2-D schematic of OSCAR: wall | k0 spring | cart | kc spring | motor-side slider + crank (plan S6.2).
%   h = draw_oscar(ax, [], 0, 0, engaged, scale)   create the drawing in axes ax
%   h = draw_oscar(ax, h, x_m, ym_m, engaged, scale)  move it (fast: only XData/YData change)
%
%   Drawing only: no physics. Positions come from a simulation result (res.x, res.ym).
%   Inputs:
%     ax       uiaxes / axes handle
%     h        struct of graphics handles from the previous call ([] to create)
%     x_m      cart displacement [m] (model output)
%     ym_m     motor-side displacement [m] (model input; 0 when disengaged or not applicable)
%     engaged  logical: true shows the kc spring and the motor link; false hides them
%     scale    visual amplitude factor (displacements are drawn x scale; shown in the axes title)
%   Output h: struct of handles (wall, k0 spring, cart, wheels, kc spring, slider, crank, labels).
%   Geometry is in drawing units of mm (cart rest position 300 mm from the wall).
%   Source: handout §8.4 ("2-D animation"); IMPLEMENTATION_PLAN.md §11.1.

xc0 = 300;  cw = 120; ch = 60;          % cart rest centre, width, height [drawing mm]
xm0 = 560;                               % motor-side slider rest position
xd = 1000*x_m*scale;                     % displayed displacements [drawing mm]
yd = 1000*ym_m*scale;
cx = xc0 + xd;                           % cart centre
sx = xm0 + yd;                           % slider centre

if isempty(h) || ~isfield(h, 'cart') || ~isvalid(h.cart)
    cla(ax); hold(ax, 'on');
    axis(ax, 'equal'); ax.XLim = [-20 700]; ax.YLim = [-60 140];
    ax.XTick = []; ax.YTick = []; ax.Box = 'on';
    h = struct();
    fill(ax, [-20 0 0 -20], [-40 -40 120 120], [0.6 0.6 0.6], 'EdgeColor', 'none');          % wall
    plot(ax, [-20 700], [-12 -12], 'Color', [0.4 0.4 0.4], 'LineWidth', 2);                    % rail
    h.k0 = plot(ax, NaN, NaN, 'Color', [0 0.45 0.74], 'LineWidth', 1.8);
    h.cart = patch(ax, NaN, NaN, [0.85 0.33 0.10], 'EdgeColor', 'k', 'LineWidth', 1.2);
    h.wheelL = plot(ax, NaN, NaN, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 7);
    h.wheelR = plot(ax, NaN, NaN, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 7);
    h.kc = plot(ax, NaN, NaN, 'Color', [0.47 0.67 0.19], 'LineWidth', 1.8);
    h.slider = patch(ax, NaN, NaN, [0.5 0.5 0.5], 'EdgeColor', 'k');
    h.rod = plot(ax, NaN, NaN, 'k-', 'LineWidth', 1.5);
    th = linspace(0, 2*pi, 60);
    h.crank = plot(ax, 660 + 25*cos(th), 30 + 25*sin(th), 'k-', 'LineWidth', 1.2);
    h.motor = patch(ax, [640 690 690 640], [-5 -5 65 65], [0.3 0.3 0.3], 'FaceAlpha', 0.25, 'EdgeColor', 'k');
    h.txtK0 = text(ax, 120, 75, 'k_0, c_0', 'HorizontalAlignment', 'center', 'FontSize', 9);
    h.txtKc = text(ax, 480, 75, 'k_c', 'HorizontalAlignment', 'center', 'FontSize', 9);
    h.txtM = text(ax, 665, 105, 'motor + crank', 'HorizontalAlignment', 'center', 'FontSize', 9);
    h.txtCart = text(ax, xc0, 30, 'm', 'HorizontalAlignment', 'center', 'Color', 'w', 'FontWeight', 'bold');
end

% k0 spring: wall -> cart left face
[sxv, syv] = zigzag(0, cx - cw/2, 30);
set(h.k0, 'XData', sxv, 'YData', syv);
set(h.cart, 'XData', cx + cw/2*[-1 1 1 -1], 'YData', [0 0 ch ch]);
set(h.wheelL, 'XData', cx - cw/3, 'YData', -5);
set(h.wheelR, 'XData', cx + cw/3, 'YData', -5);
set(h.txtCart, 'Position', [cx 30 0]);
% kc spring: cart right face -> slider; slider is driven by the crank (rod to the crank pin)
[kxv, kyv] = zigzag(cx + cw/2, sx - 15, 30);
set(h.kc, 'XData', kxv, 'YData', kyv);
set(h.slider, 'XData', sx + 15*[-1 1 1 -1], 'YData', [10 10 50 50]);
set(h.rod, 'XData', [sx + 15, 660], 'YData', [30 30]);
vis = matlab.lang.OnOffSwitchState(engaged);
set([h.kc h.slider h.rod h.txtKc], 'Visible', vis);
alpha = 0.25 + 0.5*engaged;
set(h.motor, 'FaceAlpha', alpha);
if scale == 1
    title(ax, 'OSCAR schematic (true scale)', 'FontSize', 9);
else
    title(ax, sprintf('OSCAR schematic (displacements drawn \\times%g)', scale), 'FontSize', 9);
end
end

function [x, y] = zigzag(x1, x2, yc)
% Spring drawn as a zigzag between x1 and x2 at height yc (drawing only).
n = 10;
xs = linspace(x1, x2, 2*n + 1);
ys = yc + [0, repmat([12 -12], 1, n - 1), 12, 0];
ys = ys(1:numel(xs));
x = xs; y = ys;
end
