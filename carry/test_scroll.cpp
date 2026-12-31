#include "Scroll.hpp"
#include <cassert>
#include <cmath>

int main() {
    for (int dir : {-1, 1}) {
        for (double width : {1096., 1536., 2560.}) {
            for (double start : {.15, .25, .5, .75, .85}) {
                const double x = width * start;
                double previous = x;
                for (int tick = 0; tick <= 220; ++tick) {
                    double p = tick / 220.;
                    auto f = Scroll::frame(width, 960, dir, p, false, 0, x, 320, x, 320);
                    assert(f.outgoing * dir <= 0 && f.incoming * dir >= 0);
                    assert(f.x > 0 && f.x < width && f.scale >= .79 && f.scale <= 1.);
                    assert((f.x - previous) * dir <= 0 && std::abs(f.x - previous) < width / 200.);
                    if (!tick) assert(f.x == x && f.y == 320 && f.scale == 1.);
                    previous = f.x;
                    if (p < .42) continue;
                    const double target = width * (dir < 0 ? .25 : .75);
                    // Even an immediate retile cannot displace the tile at release.
                    auto land = [&](double left) {
                        return Scroll::frame(width, 960, dir, left, true, p, x, 320, target, 480);
                    };
                    auto a = land(p), b = land(p/2), c = land(0);
                    assert(std::abs(a.x - f.x) < 1e-9 && a.y == f.y);
                    assert(a.scale == f.scale && a.incoming == f.incoming);
                    assert(std::abs(b.x - target) <= std::abs(a.x - target));
                    assert(b.scale >= a.scale && b.scale <= 1.);
                    assert(c.x == target && c.y == 480 && c.scale == 1. && c.incoming == 0.);
                }
            }
        }
    }
}
