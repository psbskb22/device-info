import 'package:flutter/material.dart';
import 'package:get/get.dart';

class InfoWidget extends StatelessWidget {
  final Map<String, dynamic> map;

  const InfoWidget({
    Key? key,
    required this.map,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) => map.isEmpty
      ? const Center(child: CircularProgressIndicator())
      : Column(
          children: [
            SizedBox(height: 10),
            Expanded(
              child: ListView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8.0, vertical: 5.0),
                children: map.keys.map(
                  (key) {
                    final value = map[key];
                    if (key != "" && value != "") {
                      return Container(
                        decoration: BoxDecoration(
                          color: Get.theme.primaryColor.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 30),
                        margin: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              "${key}:",
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 17),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                '$value',
                                maxLines: 10,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 17),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return Container();
                  },
                ).toList(),
              ),
            ),
          ],
        );
}
