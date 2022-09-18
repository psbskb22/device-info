import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CustomSnackbar {
  static infoSnackbar({
    required String title,
    required String description,
    SnackPosition snackPosition = SnackPosition.BOTTOM,
  }) {
    Get.closeAllSnackbars();
    Get.snackbar(
      title,
      description,
      margin: const EdgeInsets.all(10),
      colorText: Get.theme.primaryColor,
      backgroundColor: Get.theme.backgroundColor,
      boxShadows: [
        const BoxShadow(
          color: Colors.black45,
          blurRadius: 10,
          offset: Offset(5, 5),
        ),
      ],
      snackPosition: snackPosition,
    );
  }

  static warningSnackbar({
    required String description,
    SnackPosition snackPosition = SnackPosition.BOTTOM,
  }) {
    Get.closeAllSnackbars();
    Get.snackbar(
      "Warning",
      description,
      margin: const EdgeInsets.all(10),
      colorText: Colors.orange,
      backgroundColor: Get.theme.backgroundColor,
      boxShadows: [
        const BoxShadow(
          color: Colors.black45,
          blurRadius: 10,
          offset: Offset(5, 5),
        ),
      ],
      snackPosition: snackPosition,
    );
  }

  static errorSnackbar({
    required String description,
    SnackPosition snackPosition = SnackPosition.BOTTOM,
  }) {
    Get.closeAllSnackbars();
    Get.snackbar(
      "Error",
      description,
      margin: const EdgeInsets.all(10),
      colorText: Colors.redAccent,
      backgroundColor: Get.theme.backgroundColor,
      boxShadows: [
        const BoxShadow(
          color: Colors.black45,
          blurRadius: 10,
          offset: Offset(5, 5),
        ),
      ],
      snackPosition: snackPosition,
    );
  }
}
