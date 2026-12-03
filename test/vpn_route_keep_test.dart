import 'package:fl_clash/models/clash_config.dart';
import 'package:flutter_test/flutter_test.dart';

/// Tailnet subnets live under 10/8, which `bypassPrivateRoute` normally strips
/// from the VpnService route list. If they stay stripped, packets to the LAN
/// never enter the TUN and every tailnet access times out (device evidence:
/// no `[TCP]` lines for 10.1.30.x while the Tailscale card listed the routes).
void main() {
  test('tailnet subnet survives the private-route bypass', () async {
    const tun = Tun(routeAddress: ['0.0.0.0/0']);
    final routes = await tun.vpnRouteAddress(
      bypassPrivateRoute: true,
      keepRoutes: const ['10.1.30.0/24'],
    );
    expect(routes, contains('10.1.30.0/24'));
    expect(routes, isNot(contains('10.0.0.0/8')));
  });

  test('without keepRoutes the private range is still bypassed', () async {
    const tun = Tun(routeAddress: ['0.0.0.0/0']);
    final routes = await tun.vpnRouteAddress(bypassPrivateRoute: true);
    expect(routes, isNot(contains('10.1.30.0/24')));
    expect(routes, isNot(contains('10.0.0.0/8')));
  });
}
