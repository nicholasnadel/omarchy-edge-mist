#include <hyprland/src/plugins/PluginAPI.hpp>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <cstdio>
#include <cstring>
#include <stdexcept>

// One nonblocking connection per swipe. Never cancel input or wait for the UI.
namespace {
CHyprSignalListener beginListener, updateListener, endListener;
sockaddr_un address{};
int channel = -1;
void drop() noexcept {
    if (channel >= 0) close(channel);
    channel = -1;
}
void publish(unsigned count, unsigned time, double x, double y) noexcept {
    if (channel < 0) return;
    char line[100];
    const int len = snprintf(line, sizeof line, "%u %u %d %d\n", count, time,
                             int(x * 1000), int(y * 1000));
    if (len <= 0 || len >= int(sizeof line) ||
        send(channel, line, len, MSG_NOSIGNAL | MSG_DONTWAIT) != len) drop();
}
}
APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }
APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE) {
    if (strcmp(__hyprland_api_get_hash(),__hyprland_api_get_client_hash()))
        throw std::runtime_error("Edge Mist requires matching Hyprland headers");
    const char* dir = getenv("XDG_RUNTIME_DIR");
    address.sun_family = AF_UNIX;
    if (!dir || snprintf(address.sun_path,sizeof address.sun_path,"%s/edge-mist-%d.sock",dir,getpid()) >= int(sizeof address.sun_path))
        throw std::runtime_error("Missing or long runtime directory");
    auto& swipe = Event::bus()->m_events.gesture.swipe;
    beginListener = swipe.begin.listen([](const IPointer::SSwipeBeginEvent& e, Event::SCallbackInfo&) {
        drop();
        if (e.fingers != 3 && e.fingers != 4) return;
        channel = socket(AF_UNIX, SOCK_STREAM | SOCK_NONBLOCK | SOCK_CLOEXEC, 0);
        if (channel < 0) return;
        if (connect(channel, reinterpret_cast<sockaddr*>(&address),sizeof address)) { drop(); return; }
        publish(e.fingers, e.timeMs, 0, 0);
    });
    updateListener = swipe.update.listen([](const IPointer::SSwipeUpdateEvent& e, Event::SCallbackInfo&) {
        publish(e.fingers, e.timeMs, e.delta.x, e.delta.y);
    });
    endListener = swipe.end.listen([](const IPointer::SSwipeEndEvent& e, Event::SCallbackInfo&) {
        publish(0, e.timeMs, e.cancelled ? 1 : 0, 0);
        drop();
    });
    return {"edge-mist", "Passive swipe feedback for this session", "local", "1.0"};
}
APICALL EXPORT void PLUGIN_EXIT() {
    beginListener.reset();
    updateListener.reset();
    endListener.reset();
    drop();
}
