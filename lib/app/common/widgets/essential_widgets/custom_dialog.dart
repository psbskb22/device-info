import 'package:flutter/material.dart';
import 'package:get/get.dart';

class CustomDialog {
  static infoDialog({
    String? imagePath,
    required String title,
    String? subtitle,
    String? description,
    String buttonText = "Ok",
    Function? onPressed,
  }) {
    return Get.dialog(AlertDialog(
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: ListBody(
          children: <Widget>[
            Visibility(
              visible: subtitle != null,
              child: Text('$subtitle'),
            ),
            Visibility(
              visible: description != null,
              child: Text('$description'),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        Row(
          children: [
            Expanded(
              child: MaterialButton(
                color: Get.theme.primaryColor,
                onPressed: () {
                  if (onPressed != null) onPressed();
                  Get.back();
                },
                child: const Text('Ok'),
              ),
            ),
          ],
        ),
      ],
    ));
  }

  static warningDialog({
    String? imagePath,
    String? description,
    String buttonText = "Ok",
    Function? onPressed,
  }) {
    return Get.dialog(AlertDialog(
      title: Row(
        children: [
          const Icon(Icons.error, color: Colors.orange),
          const Text(
            'Warning',
            style: const TextStyle(
                fontWeight: FontWeight.w800, color: Colors.redAccent),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: ListBody(
          children: <Widget>[
            Visibility(
              visible: description != null,
              child: Text('$description'),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        Row(
          children: [
            Expanded(
              child: MaterialButton(
                color: Get.theme.primaryColor,
                onPressed: () {
                  if (onPressed != null) onPressed();
                  Get.back();
                },
                child: const Text('Ok'),
              ),
            ),
          ],
        ),
      ],
    ));
  }

  static errorDialog({
    String? imagePath,
    String? description,
    String buttonText = "Ok",
    Function? onPressed,
  }) {
    return Get.dialog(AlertDialog(
      title: Row(
        children: const [
          Icon(Icons.error, color: Colors.orange),
          Text(
            'Error',
            style:
                TextStyle(fontWeight: FontWeight.w800, color: Colors.redAccent),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: ListBody(
          children: <Widget>[
            Visibility(
              visible: description != null,
              child: Text('$description'),
            ),
          ],
        ),
      ),
      actions: <Widget>[
        Row(
          children: [
            Expanded(
              child: MaterialButton(
                color: Get.theme.primaryColor,
                onPressed: () {
                  if (onPressed != null) onPressed();
                  Get.back();
                },
                child: const Text('Ok'),
              ),
            ),
          ],
        ),
      ],
    ));
  }
}
