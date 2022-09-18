import 'dart:async';

import 'package:battery_info/battery_info_plugin.dart';
import 'package:get/get.dart';

class HomeController extends GetxController {
  final batteryHealth = "".obs;
  final batteryPercentage = 0.obs;
  final batteryChargingStatus = "".obs;
  final batteryCurrentAverage = 0.obs;
  final batteryChargeTimeRemaining = 0.obs;
  final batteryCapacity = 0.0.obs;
  final batteryVoltage = 0.obs;
  @override
  void onInit() {
    initialization();
    Timer.periodic(const Duration(seconds: 5), (timer) {
      initialization();
    });

    super.onInit();
  }

  Future<void> initialization() async {
    batteryHealth.value =
        (await BatteryInfoPlugin().androidBatteryInfo)!.health!;
    batteryPercentage.value =
        (await BatteryInfoPlugin().androidBatteryInfo)!.batteryLevel!;
    batteryChargingStatus.value =
        (await BatteryInfoPlugin().androidBatteryInfo)!.chargingStatus!.index ==
                0
            ? "Charging"
            : "Discharging";
    batteryCurrentAverage.value = DateTime.fromMicrosecondsSinceEpoch(
            -(await BatteryInfoPlugin().androidBatteryInfo)!.currentAverage!)
        .minute;
    batteryChargeTimeRemaining.value =
        ((await BatteryInfoPlugin().androidBatteryInfo)!.chargeTimeRemaining! /
                1000 /
                60)
            .truncate();
    batteryCapacity.value =
        ((await BatteryInfoPlugin().androidBatteryInfo)!.batteryCapacity!) /
            1000;
    batteryVoltage.value =
        (await BatteryInfoPlugin().androidBatteryInfo)!.voltage!;
  }
}
