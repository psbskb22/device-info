import 'package:flutter/material.dart';
import 'package:get/get.dart';

class FutureProgressIndicator<T> extends StatelessWidget {
  final Future<T>? future;
  final Function(T?) callback;
  const FutureProgressIndicator(
      {Key? key, required this.future, required this.callback})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
        future: future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.done) {
            callback(snapshot.data);
            Get.back();
            //Navigator.of(context).pop();
          }
          return Center(
            child: Container(
              height: 100,
              width: 100,
              padding: EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.grey,
                borderRadius: BorderRadius.circular(20),
              ),
              child: CircularProgressIndicator(
                strokeWidth: 5,
                color: Theme.of(context).primaryColor,
              ),
            ),
          );
        });
  }
}

class FutureLoading<T> {
  Future<T?> loader(Future<T>? future) async {
    T? result;
    await Get.dialog(FutureProgressIndicator<T>(
        future: future,
        callback: (value) {
          result = value;
        }));
    return result;
  }
}
