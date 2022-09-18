import 'package:http/http.dart' as http;

Future<String?> checkImageURL(String? url) async {
  if (url == null) return null;
  var response = await http.get(Uri.parse(url));
  if (response.statusCode == 200) {
    return url;
  } else {
    return null;
  }
}
