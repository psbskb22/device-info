import 'package:google_fonts/google_fonts.dart';
import 'package:material_ui/material_ui.dart';

class CustomText extends StatelessWidget {
  final String text;
  final double? fontSize;
  final FontWeight? fontWeight;
  final TextOverflow? overflow;
  final TextAlign textAlign;
  final int? maxLines;
  final Color? color;

  const CustomText(
    this.text, {
    super.key,
    this.fontSize = 15,
    this.fontWeight = FontWeight.normal,
    this.overflow = TextOverflow.visible,
    this.textAlign = TextAlign.left,
    this.maxLines,
    this.color = Colors.black,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      overflow: overflow,
      textAlign: textAlign,
      maxLines: maxLines,
      style: GoogleFonts.roboto(
        fontSize: fontSize,
        fontWeight: fontWeight,
        color: color,
      ),
    );
  }
}
