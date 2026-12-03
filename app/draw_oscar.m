function h = draw_oscar(ax, h, x_m, ym_m, engaged, scale, theta)
%DRAW_OSCAR  2-D drawing of OSCAR: wall | k0 spring + c0 damper | cart on its rail | kc spring | motor-side
%   carriage, connecting rod and crank on the motor (plan S6.2). Drawing only: no physics.
%   h = draw_oscar(ax, [], 0, 0, engaged, 1)               create the drawing in axes ax
%   h = draw_oscar(ax, h, x_m, ym_m, engaged, scale)       move it (fast: only XData/YData change)
%   h = draw_oscar(ax, h, 0, 0, false, 1, theta)           motor on its own: the crank turns by theta,
%                                                          nothing is connected to the cart
%   Inputs:
%     ax       uiaxes / axes handle
%     h        struct of graphics handles from the previous call ([] to create)
%     x_m      cart displacement [m] (from a simulation result, res.x)
%     ym_m     motor-side displacement [m] (res.ym; 0 when disengaged or not applicable)
%     engaged  logical: true shows the kc spring, carriage and rod; false hides them and dims the motor
%     scale    displacements are drawn x scale (a note in the corner says so when scale ~= 1)
%     theta    optional motor shaft angle [rad] (res.theta) for the motor-only view; NaN otherwise
%   Output h: struct of graphics handles.
%   Geometry is in drawing units of about 1 mm: rail top at y = 0, wheels sit on it, cart rest centre
%   x = 320 mm from the wall. Displacements are clipped to +-60 drawing units so parts never overlap.
%   Source: handout §8.4 ("2-D animation"); IMPLEMENTATION_PLAN.md §11.1.

if nargin < 7 || isempty(theta), theta = NaN; end
S = ui_style();
G.xc0 = 320; G.cw = 150; G.cy0 = 22; G.ch = 68; G.rw = 11; G.wheelDx = 48;   % cart
G.ky = 70; G.cy = 38; G.rod = 140;                                          % k0 spring and c0 damper
G.sx0 = 600; G.sw = 36; G.sy0 = 12; G.sh = 68; G.srw = 6; G.kcy = 56;        % carriage, kc spring
G.mc = [750 56]; G.R = 30;                                                   % crank centre, radius
LIM = 60;
motorOnly = ~isnan(theta);

xd = max(-LIM, min(LIM, 1000*x_m*scale));     % displayed displacements [drawing units]
yd = max(-LIM, min(LIM, 1000*ym_m*scale));
cx = G.xc0 + xd;
sx = G.sx0 + yd;

if isempty(h) || ~isstruct(h) || ~isfield(h, 'cart') || ~isvalid(h.cart)
    h = create(ax, G, S);
end

% ---- cart: body, wheels (rolling), label
[bx, by] = rrect(cx, G.cy0, G.cw, G.ch, 9);
set(h.cart, 'XData', bx, 'YData', by);
set(h.cartTxt, 'Position', [cx, G.cy0 + G.ch/2, 0]);
roll = -xd / G.rw;
moveWheel(h.wL, cx - G.wheelDx, G.rw, G.rw, roll);
moveWheel(h.wR, cx + G.wheelDx, G.rw, G.rw, roll);

% ---- k0 spring and c0 damper: wall (x = 0) -> cart left face
left = cx - G.cw/2;
[sxv, syv] = coil(0, left, G.ky, 9, 9);
set(h.k0, 'XData', sxv, 'YData', syv);
set(h.k0Txt, 'Position', [left/2, G.ky + 17, 0]);
px = left - G.rod;                                   % piston inside the fixed cylinder
set(h.piston, 'XData', [px px], 'YData', G.cy + [-7 7]);
set(h.pistonRod, 'XData', [px left], 'YData', [G.cy G.cy]);

% ---- kc spring, carriage and connecting rod (engaged only)
right = cx + G.cw/2;
[kx, ky] = coil(right, sx - G.sw/2, G.kcy, 8, 8);
set(h.kc, 'XData', kx, 'YData', ky);
set(h.kcTxt, 'Position', [(right + sx - G.sw/2)/2, G.kcy + 17, 0]);
[qx, qy] = rrect(sx, G.sy0, G.sw, G.sh, 5);
set(h.carriage, 'XData', qx, 'YData', qy);
moveWheel(h.sL, sx - 10, G.srw, G.srw, 0);
moveWheel(h.sR, sx + 10, G.srw, G.srw, 0);
if motorOnly
    phi = theta;                                     % shaft angle drives the crank pin directly
    pin = G.mc + G.R*[cos(phi), sin(phi)];
else
    phi = asin(max(-1, min(1, yd/G.R)));             % drawing: pin follows the carriage
    pin = G.mc + G.R*[sin(phi), cos(phi)];
end
set(h.arm, 'XData', [G.mc(1) pin(1)], 'YData', [G.mc(2) pin(2)]);
set(h.pin, 'XData', pin(1), 'YData', pin(2));
set(h.link, 'XData', [sx + G.sw/2, pin(1)], 'YData', [G.kcy, pin(2)]);

linked = engaged && ~motorOnly;
vis = matlab.lang.OnOffSwitchState(linked);
set([h.kc h.kcTxt h.carriage h.link h.sL.disc h.sL.hub h.sL.spoke h.sR.disc h.sR.hub h.sR.spoke], 'Visible', vis);
active = linked || motorOnly;
if active
    set(h.motor, 'FaceAlpha', 1); set([h.arm h.pin], 'Color', S.ink); set(h.crank, 'EdgeColor', S.steel);
    set(h.motorTxt, 'Color', S.ink);
else
    set(h.motor, 'FaceAlpha', 0.35); set([h.arm h.pin], 'Color', S.ground); set(h.crank, 'EdgeColor', S.ground);
    set(h.motorTxt, 'Color', S.ground);
end
cartVis = matlab.lang.OnOffSwitchState(~motorOnly);
set([h.cart h.cartTxt h.k0 h.k0Txt h.piston h.pistonRod h.cyl h.c0Txt h.wL.disc h.wL.hub h.wL.spoke ...
    h.wR.disc h.wR.hub h.wR.spoke], 'Visible', cartVis);

if scale == 1 || motorOnly
    set(h.note, 'String', '');
else
    if scale >= 1                                     % %g would print 1e+03 for x1000
        set(h.note, 'String', sprintf('motion drawn ×%d', round(scale)));
    else
        set(h.note, 'String', sprintf('motion drawn ×%.2f', scale));
    end
end
end

% ======================================================================= creation
function h = create(ax, G, S)
cla(ax); hold(ax, 'on');
set(ax, 'XLim', [-50 820], 'YLim', [-34 128], 'DataAspectRatio', [1 1 1], 'XTick', [], 'YTick', [], ...
    'XColor', 'none', 'YColor', 'none', 'Color', S.card, 'Box', 'off');
try ax.Toolbar.Visible = 'off'; catch, end
try ax.Interactions = []; catch, end
h = struct();
% ground: soft band, rail, hatching
fill(ax, [-50 820 820 -50], [-34 -34 -8 -8], S.groundSoft, 'EdgeColor', 'none');
fill(ax, [-50 820 820 -50], [-8 -8 0 0], S.ground, 'EdgeColor', 'none');
for xh = -40:22:810
    plot(ax, [xh xh - 10], [-8 -20], 'Color', S.ground, 'LineWidth', 1);
end
% wall
fill(ax, [-50 0 0 -50], [-8 -8 118 118], S.groundSoft, 'EdgeColor', S.ground, 'LineWidth', 1.2);
for yh = 2:18:110
    plot(ax, [-50 -40], [yh yh - 10], 'Color', S.ground, 'LineWidth', 1);
end
% c0 damper: fixed cylinder from the wall
cy = G.cy;
h.cyl = plot(ax, [0 20 NaN 20 20 NaN 20 170 NaN 20 170], ...          % mount, closed end, open tube
    [cy cy NaN cy - 9 cy + 9 NaN cy + 9 cy + 9 NaN cy - 9 cy - 9], 'Color', S.steel, 'LineWidth', 1.6);
h.piston = plot(ax, NaN, NaN, 'Color', S.steel, 'LineWidth', 3);
h.pistonRod = plot(ax, NaN, NaN, 'Color', S.steel, 'LineWidth', 1.6);
h.c0Txt = text(ax, 95, 18, 'c_0', 'HorizontalAlignment', 'center', 'FontSize', 12, 'Color', S.muted);
% springs
h.k0 = plot(ax, NaN, NaN, 'Color', S.steel, 'LineWidth', 1.8);
h.k0Txt = text(ax, 0, 0, 'k_0', 'HorizontalAlignment', 'center', 'FontSize', 12, 'Color', S.muted);
h.kc = plot(ax, NaN, NaN, 'Color', S.steel, 'LineWidth', 1.8);
h.kcTxt = text(ax, 0, 0, 'k_c', 'HorizontalAlignment', 'center', 'FontSize', 12, 'Color', S.muted);
% motor body and crank (static), arm / pin / connecting rod (moving)
[mx, my] = rrect(G.mc(1), 6, 96, 96, 10);
h.motor = patch(ax, mx, my, S.groundSoft, 'EdgeColor', S.ground, 'LineWidth', 1.2);
th = linspace(0, 2*pi, 72);
h.crank = patch(ax, G.mc(1) + G.R*cos(th), G.mc(2) + G.R*sin(th), S.card, 'EdgeColor', S.steel, 'LineWidth', 1.6);
h.motorTxt = text(ax, G.mc(1), 114, 'motor', 'HorizontalAlignment', 'center', 'FontSize', 12, 'Color', S.ink);
h.arm = plot(ax, NaN, NaN, 'Color', S.ink, 'LineWidth', 2.5);
h.pin = plot(ax, NaN, NaN, 'o', 'Color', S.ink, 'MarkerFaceColor', S.card, 'MarkerSize', 6, 'LineWidth', 1.5);
h.link = plot(ax, NaN, NaN, 'Color', S.steel, 'LineWidth', 2.5);
% carriage (motor side) on two small wheels
h.carriage = patch(ax, NaN, NaN, S.ground, 'EdgeColor', S.steel, 'LineWidth', 1.2);
h.sL = makeWheel(ax, S, G.srw); h.sR = makeWheel(ax, S, G.srw);
% cart on two wheels
h.cart = patch(ax, NaN, NaN, S.cart, 'EdgeColor', S.cartEdge, 'LineWidth', 1.4);
h.cartTxt = text(ax, 0, 0, 'm', 'HorizontalAlignment', 'center', 'VerticalAlignment', 'middle', ...
    'FontSize', 16, 'FontWeight', 'bold', 'Color', [1 1 1]);
h.wL = makeWheel(ax, S, G.rw); h.wR = makeWheel(ax, S, G.rw);
% scale note
h.note = text(ax, -44, 124, '', 'FontSize', 11, 'Color', S.muted, 'VerticalAlignment', 'top');
end

function w = makeWheel(ax, S, r)
th = linspace(0, 2*pi, 40);
w.th = th; w.r = r;
w.disc = patch(ax, r*cos(th), r*sin(th), S.steel, 'EdgeColor', 'none');
w.hub = patch(ax, 0.35*r*cos(th), 0.35*r*sin(th), S.groundSoft, 'EdgeColor', 'none');
w.spoke = plot(ax, NaN, NaN, 'Color', S.groundSoft, 'LineWidth', 1.4);
end

function moveWheel(w, x, y, r, ang)
set(w.disc, 'XData', x + r*cos(w.th), 'YData', y + r*sin(w.th));
set(w.hub, 'XData', x + 0.35*r*cos(w.th), 'YData', y + 0.35*r*sin(w.th));
a = ang + [0 pi NaN pi/2 3*pi/2];
set(w.spoke, 'XData', x + 0.8*r*cos(a), 'YData', y + 0.8*r*sin(a));
end

% ======================================================================= shapes
function [x, y] = coil(x1, x2, yc, n, amp)
% Spring as an even coil between x1 and x2 at height yc: straight leads, then n turns of equal pitch.
L = max(x2 - x1, 1);
lead = min(14, 0.12*L);
s = linspace(0, 1, 24*n + 1);
x = [x1, x1 + lead + s*(L - 2*lead), x1 + L];
y = [yc, yc + amp*sin(2*pi*n*s), yc];
end

function [x, y] = rrect(xc, y0, w, h, r)
% Rounded rectangle with bottom edge at y0, centred on xc.
r = min(r, min(w, h)/2);
t = linspace(0, pi/2, 8);
x0 = xc - w/2; x1 = xc + w/2; y1 = y0 + h;
x = [x1 - r + r*cos(t), x0 + r + r*cos(t + pi/2), x0 + r + r*cos(t + pi), x1 - r + r*cos(t + 3*pi/2)];
y = [y1 - r + r*sin(t), y1 - r + r*sin(t + pi/2), y0 + r + r*sin(t + pi), y0 + r + r*sin(t + 3*pi/2)];
end
