import 'package:material_ui/material_ui.dart';

/// The BeatBox is a cardboard box with arcade buttons: brown board, black print, bright plastic.
abstract final class BoxColors {
  static const board = Color(0xffcda273);
  static const boardLight = Color(0xffdcb88d);
  static const boardEdge = Color(0xffa97d4f);
  static const ink = Color(0xff21170f);
  static const paper = Color(0xfff8eedc);
  static const red = Color(0xffd63a2c);
  static const yellow = Color(0xfff3b61f);
  static const blue = Color(0xff2a6fc0);
  static const green = Color(0xff2f9455);

  static const groups = [red, yellow, blue, green];
}

const printed = TextStyle(
  fontFamily: 'Barlow Condensed',
  fontWeight: FontWeight.w700,
  color: BoxColors.ink,
);

final boardTheme = ThemeData(
  fontFamily: 'Barlow',
  scaffoldBackgroundColor: BoxColors.board,
  colorScheme: ColorScheme.fromSeed(
    seedColor: BoxColors.red,
    primary: BoxColors.red,
    surface: BoxColors.paper,
    onSurface: BoxColors.ink,
  ),
  sliderTheme: const SliderThemeData(
    activeTrackColor: BoxColors.ink,
    inactiveTrackColor: BoxColors.boardEdge,
    thumbColor: BoxColors.red,
    trackHeight: 4,
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      foregroundColor: BoxColors.ink,
      side: const BorderSide(color: BoxColors.ink, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    ),
  ),
);
