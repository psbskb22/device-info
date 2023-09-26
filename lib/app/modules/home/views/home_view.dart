import 'package:device_info/app/common/functions/essential_functions/essentail_functions.dart';
import 'package:device_info/app/common/widgets/essential_widgets/custom_text.dart';
import 'package:device_info/app/modules/home/infos/application_info_page.dart';
import 'package:device_info/app/modules/home/infos/device_info_page.dart';
import 'package:device_info/app/modules/home/infos/network_info_page.dart';
import 'package:flutter/material.dart';

import 'package:get/get.dart';
import 'package:liquid_progress_indicator_v2/liquid_progress_indicator.dart';

import '../controllers/home_controller.dart';

class HomeView extends GetView<HomeController> {
  const HomeView({Key? key}) : super(key: key);
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Get.theme.primaryColor.withOpacity(0.3),
            ),
            child: SafeArea(
              child: AspectRatio(
                aspectRatio: 1,
                child: Obx(
                  () => LiquidCircularProgressIndicator(
                    value: controller.batteryPercentage.value /
                        100, // Defaults to 0.5.
                    valueColor: AlwaysStoppedAnimation(Get.theme
                        .primaryColor), // Defaults to the current Theme's accentColor.
                    backgroundColor: Colors
                        .white, // Defaults to the current Theme's backgroundColor.
                    borderColor: Get.theme.primaryColor,
                    borderWidth: 10,
                    direction: Axis
                        .vertical, // The direction the liquid moves (Axis.vertical = bottom to top, Axis.horizontal = left to right). Defaults to Axis.vertical.
                    center: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        CustomText(
                          "${controller.batteryPercentage.value}%",
                          fontSize: 80,
                          fontWeight: FontWeight.w900,
                          color: Colors.black.withOpacity(0.2),
                        ),
                        CustomText(
                          "${controller.batteryHealth.value.idToTitle()} (${controller.batteryVoltage.value} mV)",
                          fontSize: 20,
                          fontWeight: FontWeight.w900,
                          color: Colors.black.withOpacity(0.2),
                        ),
                        CustomText(
                          "${controller.batteryChargingStatus.value} (${controller.batteryCapacity.value.toInt()} mAh)",
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          color: Colors.black.withOpacity(0.2),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const Expanded(child: InfoTabBar()),
        ],
      ),
    );
  }
}

class InfoTabBar extends StatelessWidget {
  const InfoTabBar({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      initialIndex: 1,
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          backgroundColor: Get.theme.primaryColor.withOpacity(0.3),
          elevation: 0,
          toolbarHeight: 32,
          leading: Container(),
          bottom: const TabBar(
            indicatorWeight: 6,
            padding: EdgeInsets.only(bottom: 16),
            indicatorPadding: EdgeInsets.only(left: 32, right: 32),
            tabs: <Widget>[
              Tab(
                icon: Icon(Icons.settings_applications),
              ),
              Tab(
                icon: Icon(Icons.device_hub),
              ),
              Tab(
                icon: Icon(Icons.network_check),
              ),
            ],
          ),
        ),
        body: const TabBarView(
          children: <Widget>[
            Center(
              child: ApplicationInfoPage(),
            ),
            Center(
              child: DeviceInfoPage(),
            ),
            Center(
              child: NetworkInfoPage(),
            ),
          ],
        ),
      ),
    );
  }
}
