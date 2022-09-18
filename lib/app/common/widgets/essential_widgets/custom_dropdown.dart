import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'custom_dropdown_item.dart';
import 'custom_text.dart';

class CustomDropdown extends StatefulWidget {
  const CustomDropdown(
      {Key? key,
      this.items = const [],
      this.width,
      this.onChange,
      this.dropdownLabel,
      this.hint,
      this.dropdownHeight,
      this.selectedItem,
      this.borderColor = Colors.black,
      this.borderWidth = 1,
      this.hintColor,
      this.enable = true,
      this.hintWeight})
      : super(key: key);

  final List<CustomDropdownItem> items;
  final double? width;
  final String? dropdownLabel;
  final String? hint;
  final Function(CustomDropdownItem?)? onChange;
  final double? dropdownHeight;
  final Color borderColor;
  final double borderWidth;
  final CustomDropdownItem? selectedItem;
  final bool? enable;
  final Color? hintColor;
  final FontWeight? hintWeight;

  @override
  State<StatefulWidget> createState() {
    return _CustomDropdown();
  }
}

class _CustomDropdown extends State<CustomDropdown> {
  CustomDropdownItem? selectedValue;

  @override
  void initState() {
    if (widget.selectedItem != null &&
        widget.selectedItem!.value != null &&
        widget.items.isNotEmpty) {
      print("test ${widget.selectedItem!.value}");
      print("elements ${widget.items.length}");
      selectedValue = widget.items.firstWhere(
          (element) => element.value == "${widget.selectedItem!.value}");
      print("end ${selectedValue!.value}");
    }
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: ThemeData(
          hoverColor: Colors.transparent, focusColor: Colors.transparent),
      child: Column(
        children: [
          if (widget.dropdownLabel != null)
            Container(
              padding: const EdgeInsets.only(bottom: 8),
              alignment: Alignment.bottomLeft,
              child: CustomText(
                widget.dropdownLabel!,
                fontSize: 16,
              ),
            ),
          Container(
            width: widget.width,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
                color: Colors.grey,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                    color: widget.borderColor, width: widget.borderWidth)),
            height: widget.dropdownHeight ?? 48,
            child: widget.items.isNotEmpty
                ? DropdownButtonHideUnderline(
                    child: DropdownButton<CustomDropdownItem>(
                        isExpanded: true,
                        underline: null,
                        hint: CustomText(
                          widget.hint ?? "",
                          color: widget.hintColor,
                          fontWeight: widget.hintWeight,
                        ),
                        icon: const Icon(Icons.keyboard_arrow_down,
                            color: Colors.grey),
                        value: selectedValue,
                        items: widget.items.map((CustomDropdownItem value) {
                          return DropdownMenuItem<CustomDropdownItem>(
                            value: value,
                            child: CustomText(
                              value.value ?? "",
                              color: Colors.black,
                            ),
                          );
                        }).toList(),
                        onChanged: (value) {
                          setState(() {
                            selectedValue = value;
                          });
                          if (widget.onChange != null) widget.onChange!(value);
                          // Provider.of<HomePageProvider>(context, listen: false).setActiveInventory(false);
                        }),
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        alignment: Alignment.centerRight,
                        width: 25,
                        height: 25,
                        child: const CircularProgressIndicator(
                          color: Colors.grey,
                          strokeWidth: 2,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
