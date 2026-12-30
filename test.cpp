#include "listener.cpp"
// Stand-ins for unrelated definitions from the compositor.
Log::CLogger::CLogger() = default;
CHyprColor::CHyprColor(float,float,float,float) {}
#include <cassert>
#include <poll.h>
namespace Event {
UP<CEventBus>& bus() {
    static auto instance = makeUnique<CEventBus>();
    return instance;
}
}
APICALL const char* __hyprland_api_get_hash() { return __hyprland_api_get_client_hash(); }
int main(){
    PLUGIN_INIT(nullptr);
    auto& bus = Event::bus()->m_events.gesture.swipe;
    Event::SCallbackInfo info{};
    int receiver = socket(AF_UNIX, SOCK_STREAM|SOCK_CLOEXEC, 0);
    assert(bind(receiver, (sockaddr*)&address, sizeof address)==0 && listen(receiver,1)==0);
    bus.begin.emit({1,2},info);
    assert(channel==-1);
    for(unsigned n:{3u,4u}){
        bus.begin.emit({1,n},info);
        assert(channel>=0);
        int peer = accept(receiver,nullptr,nullptr);
        assert(peer>=0);
        bus.update.emit({2,n,{-13.25,0.25}},info);
        bus.end.emit({3,false},info);
        char data[128]{};
        assert(recv(peer,data,sizeof data,MSG_WAITALL)>0);
        assert(std::string(data)==std::to_string(n)+" 1 0 0\n"+std::to_string(n)+" 2 -13250 250\n0 3 0 0\n");
        assert(!info.cancelled && channel==-1);
        close(peer);
    }
    close(receiver);
    unlink(address.sun_path);
    bus.begin.emit({1,3},info);
    assert(channel==-1);
    PLUGIN_EXIT();
    bus.begin.emit({2,4},info);
    puts("Swipe observer tests passed");
}
