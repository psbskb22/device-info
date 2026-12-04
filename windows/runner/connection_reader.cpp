// winsock2.h has to come before windows.h, which the rest of the runner
// includes, so this lives in its own file.
#include <winsock2.h>
#include <ws2ipdef.h>
#include <iphlpapi.h>

#include "connection_reader.h"

#include <cstring>

namespace {

// The interface Windows would send traffic for |address| through, if it is
// up.
bool RouteInterface(const sockaddr* address, MIB_IF_ROW2* row) {
  DWORD index = 0;
  if (GetBestInterfaceEx(const_cast<sockaddr*>(address), &index) !=
      NO_ERROR) {
    return false;
  }
  std::memset(row, 0, sizeof(*row));
  row->InterfaceIndex = index;
  return GetIfEntry2(row) == NO_ERROR && row->OperStatus == IfOperStatusUp;
}

std::string TypeName(IFTYPE type) {
  switch (type) {
    case IF_TYPE_IEEE80211:
      return "wifi";
    case IF_TYPE_ETHERNET_CSMACD:
      return "ethernet";
    case IF_TYPE_WWANPP:
    case IF_TYPE_WWANPP2:
      return "mobile";
    // VPN clients such as WireGuard add tunnel or virtual adapters.
    case IF_TYPE_PPP:
    case IF_TYPE_TUNNEL:
    case IF_TYPE_PROP_VIRTUAL:
      return "vpn";
    default:
      return "other";
  }
}

}  // namespace

std::vector<std::string> ReadConnection() {
  // Ask which interface reaches a public address (Google's DNS), over IPv4
  // and then IPv6. Nothing is sent.
  sockaddr_in ipv4 = {};
  ipv4.sin_family = AF_INET;
  ipv4.sin_addr.S_un.S_addr = 0x08080808;  // 8.8.8.8 in any byte order.

  sockaddr_in6 ipv6 = {};
  ipv6.sin6_family = AF_INET6;
  const unsigned char google_dns[16] = {0x20, 0x01, 0x48, 0x60, 0x48, 0x60, 0,
                                        0,    0,    0,    0,    0,    0,    0,
                                        0x88, 0x88};
  std::memcpy(&ipv6.sin6_addr, google_dns, sizeof(google_dns));

  MIB_IF_ROW2 row;
  if (RouteInterface(reinterpret_cast<sockaddr*>(&ipv4), &row) ||
      RouteInterface(reinterpret_cast<sockaddr*>(&ipv6), &row)) {
    return {TypeName(row.Type)};
  }
  return {};
}
