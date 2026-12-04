import 'package:flutter/foundation.dart' show debugPrint;

void printWrapped(String text) {
  final pattern = RegExp('.{1,800}'); // 800 is the size of each chunk
  pattern.allMatches(text).forEach((match) => debugPrint(match.group(0)));
}

List<String> splitString(String string, int subDivision) {
  List<String> stringList = [];
  int n = string.length;
  int division = n ~/ subDivision;
  for (int i = 1; i <= subDivision; i++) {
    i == subDivision
        ? stringList.add(string.substring((i - 1) * division, n))
        : stringList.add(string.substring((i - 1) * division, i * division));
  }
  return stringList;
}

String joinString(List<String> stringList) {
  String newString = "";
  for (var str in stringList) {
    newString += str;
  }
  return newString;
}

String enumToString(Object o) => o.toString().split('.').last;

extension StringCasingExtension on String {
  String toCapitalized() =>
      length > 0 ? '${this[0].toUpperCase()}${substring(1)}' : '';
  String toTitleCase() => replaceAll(RegExp(' +'), ' ')
      .split(' ')
      .map((str) => str.toCapitalized())
      .join(' ');

  String toId() =>
      length > 0 ? toLowerCase().replaceAll(RegExp(r' '), '-') : '';

  String idToTitle() => length > 0
      ? replaceAll(RegExp(r'-'), ' ')
          .replaceAll(RegExp(r'_'), ' ')
          .toTitleCase()
      : '';

  String removeHTMLChar() => length > 0
      ? replaceAll(RegExp(r'<p>'), '')
          .replaceAll(RegExp(r'</p>'), '')
          .replaceAll(RegExp(r'<div>'), '')
          .replaceAll(RegExp(r'</div>'), '')
          .replaceAll(RegExp(r'<strong>'), '')
          .replaceAll(RegExp(r'</strong>'), '')
          .replaceAll(RegExp(r'<sup>'), '')
          .replaceAll(RegExp(r'</sup>'), '')
          .replaceAll(RegExp(r'&nbsp;'), ' ')
          .replaceAll(RegExp(r'&nbsp;'), ' ')
      : '';

  String removeEmailAddress() => length > 0
      ? replaceAll(RegExp(r'@'), ' @').replaceAll(RegExp(r'\S*@\S*\s?'), '')
      : '';
}

// String weekIndexToDateString(int weekIndex) {
//   DateTime today = DateTime.now();
//   DateTime _firstDayOfTheWeek =
//       today.subtract(Duration(days: today.weekday - weekIndex));
//   return (DateFormat('yyyyMMdd').format(_firstDayOfTheWeek));
// }

// List<String> toWeekStringList(List<int> weekIndexList) {
//   List<String> dateStringList = [];
//   for (var i = 0; i < weekIndexList.length; i++) {
//     if (weekIndexList[i] == 1) {
//       dateStringList.add(weekIndexToDateString(i));
//     }
//   }
//   return dateStringList;
// }

// List<String> toMonthStringList(List<int> weekIndexList) {
//   DateTime now = DateTime.now();
//   int todayDate = DateTime.now().day;
//   int lastDate = DateTime(now.year, now.month + 1, 0).day;
//   List<String> dateStringList = [];

//   for (var i = todayDate; i < lastDate + 1; i++) {
//     for (var j = 0; j < weekIndexList.length; j++) {
//       if (weekIndexList[j] == 1) {
//         if (DateFormat('EEEE').format(
//                 DateTime(DateTime.now().year, DateTime.now().month, i)) ==
//             weekDaysName[j]) {
//           dateStringList.add(DateFormat('yyyyMMdd')
//               .format(DateTime(DateTime.now().year, DateTime.now().month, i)));
//         }
//       }
//     }
//   }
//   return dateStringList;
// }

// int getTodayWeekIndex() {
//   return weekDaysName.indexWhere(
//       (element) => element == DateFormat('EEEE').format(DateTime.now()));
// }
