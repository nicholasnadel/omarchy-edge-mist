#pragma once
#include <algorithm>

namespace Scroll {
// The old workspace starts more slowly so the tile lifts away from its
// neighbors. Only the backgrounds travel a whole monitor width.
inline double departure(double p) { return p * (.22 + .78 * p); }

struct Frame {
    double outgoing, incoming;
    double scale, x, y;
};

// Carry a single live surface above the moving workspace boundary. All
// coordinates are monitor-local logical pixels. During landing Hyprland
// animates the new tile geometry while the gesture transform unwinds.
inline Frame frame(double width, double height, int direction, double progress,
                   bool landing, double released, double startX, double startY,
                   double currentX, double currentY) {
    const double p = landing ? released : progress;
    const double remaining = landing && released > 0 ? std::clamp(progress / released, 0., 1.) : 1.;
    const double aim = width * (.5 - .12 * direction);
    const double dx = direction > 0 ? std::min(aim - startX, -.17 * startX)
                                    : std::max(aim - startX, .17 * (width - startX));
    const double heldX = startX + dx * p;
    const double heldY = startY + (height * .5 - startY) * p;
    const double lift = std::min(1., 1.85 * p) * remaining;
    return {-direction * width * departure(p), direction * width * (1. - p) * remaining,
            1. - .21 * lift, currentX + (heldX - currentX) * remaining,
            currentY + (heldY - currentY) * remaining};
}
} // namespace Scroll
