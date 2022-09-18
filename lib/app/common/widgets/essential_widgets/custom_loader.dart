import 'package:flutter/material.dart';

class CustomLoader extends StatelessWidget {
  const CustomLoader({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        height: 100,
        width: 100,
        padding: EdgeInsets.all(20),
        child: CircularProgressIndicator(
          strokeWidth: 5,
          color: Theme.of(context).primaryColor,
        ),
      ),
    );
  }
}
