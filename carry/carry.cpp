// Experimental, opt-in companion to Edge Mist. Only the configured Lua
// horizontal gesture calls this plugin. No global input hooks or captures.
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/config/ConfigValue.hpp>
#include <hyprland/src/config/shared/actions/ConfigActions.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/layout/algorithm/Algorithm.hpp>
#include <hyprland/src/layout/algorithm/tiled/dwindle/DwindleAlgorithm.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/state/workspace/Resolver.hpp>
#include <hyprland/src/state/workspace/State.hpp>
#include "Scroll.hpp"
#include <lua.hpp>
#include <algorithm>
#include <chrono>
#include <cmath>
#include <cstring>

namespace {
using namespace std::chrono_literals;
using Clock = std::chrono::steady_clock;
using Mods = Render::SRenderModifData;
constexpr auto current = Desktop::View::IGeometric::GEOMETRIC_CURRENT;

enum class Phase { idle, dragging, returning, landing };
struct Gesture {
    Phase phase = Phase::idle;
    PHLWINDOWREF window;
    PHLMONITORREF monitor;
    PHLWORKSPACEREF from, to;
    Vector2D center, savedOffset;
    float savedAlpha = 1;
    bool borrowed = false;
    int direction = 1;
    double travel = 0, progress = 0, released = 0;
    Clock::time_point start;
    std::string address;
} g;
SP<CEventLoopTimer> timer;
CHyprSignalListener stage, reload, closed, removed, pre;
bool modified = false, highlighted = false;

void damage() {
    if (auto mon = g.monitor.lock(); mon && mon->m_enabled) g_pHyprRenderer->damageMonitor(mon);
}

// The hidden neighbor only participates while dragging. Never restore a
// hidden baseline onto a workspace another action has since activated.
void releasePreview() {
    if (!g.borrowed) return;
    g.borrowed = false;
    if (auto ws = g.to.lock()) {
        ws->m_forceRendering = false;
        if (ws->visible() || ws->m_monitor != g.monitor) return;
        if (!ws->m_renderOffset->isBeingAnimated() && ws->m_renderOffset->value() == Vector2D{})
            ws->m_renderOffset->setValueAndWarp(g.savedOffset);
        if (!ws->m_alpha->isBeingAnimated() && ws->m_alpha->value() == 1.f) ws->m_alpha->setValueAndWarp(g.savedAlpha);
    }
}

void clear() {
    if (g.phase == Phase::idle) return;
    timer->updateTimeout(std::nullopt);
    releasePreview();
    damage();
    modified = false;
    g = {};
}

bool valid() {
    const auto w = g.window.lock();
    const auto mon = g.monitor.lock();
    const auto ws = g.phase == Phase::landing ? g.to.lock() : g.from.lock();
    const auto to = g.to.lock();
    return w && mon && ws && mon->m_enabled && !mon->m_activeSpecialWorkspace &&
           (!g.borrowed || (to && !to->visible() && to->m_monitor == mon)) && Desktop::focusState()->monitor() == mon &&
           Desktop::focusState()->window() == w && w->mapped() && !w->isHidden() && !w->isFloating() &&
           w->m_workspace == ws && mon->m_activeWorkspace == ws && w->m_monitor == mon &&
           !g_pSessionLockManager->isSessionLocked();
}

void animate() {
    if (g.phase == Phase::dragging || !valid()) return clear();
    const double ms = std::chrono::duration<double, std::milli>(Clock::now() - g.start).count();
    const double t = std::min(1., ms / (g.phase == Phase::landing ? 210. : 150.));
    if (t >= 1) return clear();
    g.progress = g.released * (1 - t) * (1 - t) * (1 - t);
    damage();
    timer->updateTimeout(8ms);
}

bool begin(int dir) {
    clear();
    static auto animations = CConfigValue<Config::INTEGER>("animations:enabled");
    if (!*animations) return false;
    auto mon = Desktop::focusState()->monitor();
    auto w = Desktop::focusState()->window();
    if (!mon || !w || !mon->m_activeWorkspace || mon->m_activeSpecialWorkspace ||
        g_pSessionLockManager->isSessionLocked() || w->isFloating() || w->isHidden() ||
        w->m_state & Desktop::View::WINDOW_STATE_PINNED || w->m_monitor != mon ||
        w->m_workspace != mon->m_activeWorkspace || !w->m_workspace->numberedID() ||
        Fullscreen::controller()->hasFullscreen(w->m_workspace))
        return false;
    auto from = w->m_workspace;
    if (from->m_renderOffset->isBeingAnimated() || from->m_alpha->isBeingAnimated() || from->m_forceRendering)
        return false;
    auto target = State::Workspace::resolver()->getWorkspaceTargetFromString(dir > 0 ? "r+1" : "r-1", mon);
    if (!target.valid() || *target.id == from->id()) return false;
    auto to = State::Workspace::state()->find(target);
    if (to && (to->m_monitor != mon || to->visible() || to->m_forceRendering || to->m_renderOffset->isBeingAnimated() ||
               to->m_alpha->isBeingAnimated() || Fullscreen::controller()->hasFullscreen(to)))
        return false;
    g.phase = Phase::dragging;
    g.monitor = mon;
    g.window = w;
    g.from = from;
    g.to = to;
    g.address = target.address;
    g.direction = dir;
    g.center = w->position(current) - mon->m_position + w->size(current) * .5;
    timer->updateTimeout(2s);
    return true;
}

void update(double delta) {
    if (g.phase != Phase::dragging) return;
    if (!valid() || !std::isfinite(delta)) return clear();
    timer->updateTimeout(2s);
    g.travel = std::clamp(g.travel + delta, 0., 220.);
    g.progress = g.travel / 220.;
    if (g.progress == 0) {
        releasePreview();
        damage();
        return;
    }
    if (auto to = g.to.lock(); to && !g.borrowed) {
        if (to->m_monitor != g.monitor || to->visible() || to->m_forceRendering ||
            to->m_renderOffset->isBeingAnimated() || to->m_alpha->isBeingAnimated())
            return clear();
        g.savedOffset = to->m_renderOffset->value();
        g.savedAlpha = to->m_alpha->value();
        to->m_forceRendering = g.borrowed = true;
        to->m_renderOffset->setValueAndWarp(Vector2D{});
        to->m_alpha->setValueAndWarp(1.f);
    }
    damage();
}

// Dwindle normally honors force_split even for a workspace move. Adjust
// only this committed tile, without changing how the next app will open.
void landOnSide(PHLWINDOW w, int direction) {
    if (w->isFloating() || Desktop::focusState()->window() != w) return;
    auto space = w->m_workspace->space();
    if (!space || !space->algorithm()) return;
    auto* layout = dynamic_cast<Layout::Tiled::CDwindleAlgorithm*>(space->algorithm()->tiledAlgo().get());
    if (!layout) return;
    auto node = layout->getNodeFromWindow(w);
    if (!node || !node->pParent) return;
    bool changed = false;
    if (node->pParent->pParent) {
        if (!space->layoutMsg("movetoroot")) return;
        changed = true;
    }
    auto parent = node->pParent.lock();
    if (!parent) return;
    if (parent->splitTop) {
        if (!space->layoutMsg("togglesplit")) return;
        changed = true;
    }
    if (!parent->splitTop && parent->children[direction < 0 ? 0 : 1] != node) {
        if (!space->layoutMsg("swapsplit")) return;
        changed = true;
    }
    if (changed) w->warpCursor();
}

void finish(bool cancelled) {
    if (g.phase != Phase::dragging) return;
    if (!valid()) return clear();
    if (!cancelled && g.progress >= .42) {
        auto from = g.from.lock();
        auto mon = g.monitor.lock();
        auto w = g.window.lock();
        auto target = State::Workspace::resolver()->getWorkspaceTargetFromString(g.direction > 0 ? "r+1" : "r-1", mon);
        if (!target.valid() || target.address != g.address || State::Workspace::state()->find(target) != g.to.lock())
            return clear();
        releasePreview();
        // One real move, after release.
        auto moved = Config::Actions::moveToWorkspace(target.address, false, w);
        if (g.phase != Phase::dragging || !moved || !w->m_workspace || w->m_workspace == from ||
            mon->m_activeWorkspace != w->m_workspace)
            return clear();
        landOnSide(w, g.direction);
        g.to = w->m_workspace;
        g.phase = Phase::landing;
        // Resume the departing workspace at its preview displacement.
        if (from->m_renderOffset->isBeingAnimated())
            from->m_renderOffset->setValue({-g.direction * Scroll::departure(g.progress) * mon->m_size.x, 0.});
        w->m_workspace->m_renderOffset->setValueAndWarp(Vector2D{});
        w->m_workspace->m_alpha->setValueAndWarp(1.f);
    } else
        g.phase = Phase::returning;
    g.released = g.progress;
    g.start = Clock::now();
    animate();
}

void hints(Render::CRenderContext &ctx, const Mods &mods) {
    Render::IHyprRenderer::addPassElement(
        ctx, makeUnique<CRendererHintsPassElement>(CRendererHintsPassElement::SData{mods}));
}

// Render the highlight inside the same transform as the live surface. The
// popup pass visits the window again, so add the rim just once per frame.
void highlight(Render::CRenderContext &ctx, PHLWINDOW w, PHLMONITOR mon) {
    CBorderPassElement::SBorderData rim;
    rim.box = w->geometricBox(current).translate(-mon->m_position).scale(mon->m_scale).round();
    rim.grad1 =
        Config::CGradientValueData({CHyprColor(0xff83f5eb), CHyprColor(0xffb5adff), CHyprColor(0xfff2b1d7)}, .78f);
    rim.round = w->presentation().rounding() * mon->m_scale;
    rim.roundingPower = w->presentation().roundingPower();
    rim.window = w;
    for (int width : {18, 12, 8, 5, 3}) {
        rim.borderSize = width;
        rim.a = std::min(1., g.progress * 5) * (width == 3 ? .95 : .38 / width);
        Render::IHyprRenderer::addPassElement(ctx, makeUnique<CBorderPassElement>(rim));
    }
}

void render(const Event::SRenderStageEvent &ev) {
    if (!ev.context || ev.monitor != g.monitor || g.phase == Phase::idle) return;
    auto &ctx = ev.context->get();
    if (ctx.m_mode != Render::RENDER_MODE_NORMAL || ctx.m_renderingSnapshot || ctx.m_renderingCapture || ctx.readOnlyEffects()) return;
    if (ev.stage == RENDER_POST_WINDOW && modified) {
        if (auto w = ctx.m_data.currentWindow.lock(); w && w == g.window && !highlighted) {
            highlighted = true;
            highlight(ctx, w, ev.monitor);
        }
        hints(ctx, {});
        modified = false;
        return;
    }
    if (ev.stage != RENDER_PRE_WINDOW || !valid() || g.progress <= 0) return;
    auto w = ctx.m_data.currentWindow.lock();
    if (!w || !w->m_workspace || w->m_monitor != ev.monitor || w->m_state & Desktop::View::WINDOW_STATE_PINNED) return;
    auto mon = ev.monitor;
    const bool landing = g.phase == Phase::landing;
    const auto carried = g.window.lock();
    if (!carried) return;
    const auto center = carried->position(current) - mon->m_position + carried->size(current) * .5;
    const auto f = Scroll::frame(mon->m_size.x, mon->m_size.y, g.direction, g.progress, landing, g.released,
                                 g.center.x, g.center.y, center.x, center.y);
    Mods mods;
    Vector2D shift;
    // The focused window belongs to the source before release and the
    // destination afterwards. Always give it exactly one transform.
    if (w == carried) {
        mods.modifs.emplace_back(Mods::RMOD_TYPE_SCALE, static_cast<float>(f.scale));
        shift = Vector2D{f.x, f.y} - center * f.scale;
    } else if (w->m_workspace == g.to)
        shift.x = f.incoming;
    else if (w->m_workspace == g.from && !landing)
        shift.x = f.outgoing;
    else
        return;
    mods.modifs.emplace_back(Mods::RMOD_TYPE_TRANSLATE, shift * mon->m_scale);
    ctx.m_data.noSimplify = true;
    hints(ctx, mods);
    modified = true;
}

int event(lua_State *L) {
    const std::string_view phase = luaL_checkstring(L, 1);
    if (phase == "start") {
        const int dir = luaL_checkinteger(L, 2);
        lua_pushboolean(L, (dir == 1 || dir == -1) && begin(dir));
        return 1;
    }
    if (phase == "update")
        update(luaL_checknumber(L, 2));
    else if (phase == "finish")
        finish(lua_toboolean(L, 2));
    else if (phase == "cancel")
        clear();
    return 0;
}
} // namespace

APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    if (strcmp(__hyprland_api_get_hash(), __hyprland_api_get_client_hash()))
        throw std::runtime_error("Window carry needs matching Hyprland headers");
    if (!HyprlandAPI::addLuaFunction(handle, "edge_mist", "carry", event))
        throw std::runtime_error("Could not register hl.plugin.edge_mist.carry");
    timer = makeShared<CEventLoopTimer>(std::nullopt, [](auto, void *) { animate(); }, nullptr);
    g_pEventLoopManager->addTimer(timer);
    auto &events = Event::bus()->m_events;
    pre = events.render.pre.listen([](PHLMONITOR mon) {
        if (g.phase == Phase::idle || mon != g.monitor) return;
        highlighted = false;
        if (!valid()) clear();
    });
    stage = events.render.stage.listen(render);
    closed = events.window.close.listen([](PHLWINDOW w) {
        if (w == g.window) clear();
    });
    removed = events.monitor.preRemoved.listen([](PHLMONITOR m) {
        if (m == g.monitor) clear();
    });
    reload = events.config.reloaded.listen([] { clear(); });
    return {"edge-mist-carry", "Single-window workspace glide", "local", "0.3"};
}
APICALL EXPORT void PLUGIN_EXIT() {
    clear();
    pre.reset();
    stage.reset();
    closed.reset();
    removed.reset();
    reload.reset();
    g_pEventLoopManager->removeTimer(timer);
    timer.reset();
}
