import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

class CustomInputField extends StatefulWidget {
  final String? hintText;
  final String labelText;
  final double fontSize;
  final FontWeight fontWeight;
  final IconData? icon;
  final TextEditingController controller;
  final TextInputType textInputType;
  final bool isEmail;
  final bool isPassword;
  final bool readOnly;
  final int? maxLength;
  final int? maxLines;
  final bool? isExpandable;
  final double borderWidth;
  final bool checkError;
  final Function? onTap;
  final EdgeInsetsGeometry? padding;
  final Function(String)? onChanged;
  const CustomInputField({
    Key? key,
    this.hintText,
    required this.labelText,
    this.fontSize = 15,
    this.fontWeight = FontWeight.normal,
    this.icon,
    required this.controller,
    this.textInputType = TextInputType.text,
    this.checkError = false,
    this.onTap,
    this.onChanged,
    this.maxLength,
    this.maxLines,
    this.isExpandable,
    this.borderWidth = 2,
    this.isEmail = false,
    this.isPassword = false,
    this.readOnly = false,
    this.padding,
  }) : super(key: key);

  @override
  State<CustomInputField> createState() => _CustomInputFieldState();
}

class _CustomInputFieldState extends State<CustomInputField> {
  bool isEmpty = true;
  bool isEmail = false;

  String? checkError() {
    if (widget.checkError) {
      if (isEmpty) {
        return "Text Field is Empty";
      } else {
        if (!isEmail && widget.isEmail) {
          return "Enter a Valid Email";
        } else {
          return null;
        }
      }
    } else {
      return null;
    }
  }

  @override
  void initState() {
    isEmpty = widget.controller.text.isEmpty;
    isEmail = widget.controller.text.isEmail;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: TextField(
        onTap: () {
          if (widget.onTap != null) widget.onTap!();
          setState(() {
            isEmpty = false;
          });
        },
        textAlign: TextAlign.start,
        style: GoogleFonts.roboto(
          fontSize: widget.fontSize,
          fontWeight: widget.fontWeight,
        ),
        maxLines: widget.maxLines,
        expands: widget.isExpandable ?? false,
        cursorColor: Get.theme.primaryColor,
        keyboardType: widget.textInputType,
        readOnly: widget.readOnly,
        obscureText: widget.isPassword,
        maxLength: widget.maxLength,
        onChanged: (value) {
          setState(() {
            if (widget.onChanged != null) widget.onChanged!(value);
            isEmpty = value.isEmpty;
            isEmail = value.isEmail;
          });
        },
        decoration: InputDecoration(
          prefixIcon: widget.icon != null ? Icon(widget.icon) : null,
          labelText: widget.labelText,
          hintText: widget.hintText,
          errorText: checkError(),
          contentPadding: widget.padding,
          errorBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Color.fromRGBO(245, 0, 49, 1),
              width: widget.borderWidth,
            ),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Get.theme.primaryColor,
              width: widget.borderWidth,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
            borderSide: BorderSide(
              color: Colors.black45,
              width: widget.borderWidth,
            ),
          ),
        ),
        controller: widget.controller,
        //style: AppTextStyle.boldStyle.copyWith(fontSize: 16),
      ),
    );
  }
}
