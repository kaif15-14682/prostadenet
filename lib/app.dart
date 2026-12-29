import 'dart:typed_data';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import 'content.dart';
import 'grader.dart';
import 'grading_cubit.dart';
import 'home_page.dart';

/// The two dyes used on biopsy slides give the app its colours: haematoxylin for
/// the network, eosin for the pathologist.
const haematoxylin = Color(0xFF5A3F9E);
const eosin = Color(0xFFB83A78);
const ink = Color(0xFF2E2150);
const quietInk = Color(0xFF655B7C);
const paper = Color(0xFFF4F2F7);
const line = Color(0xFFD5CFE0);

class ProstadeNetApp extends StatelessWidget {
  const ProstadeNetApp({
    super.key,
    required this.samples,
    required this.report,
    required this.grade,
  });

  final List<Sample> samples;
  final TestReport report;
  final Future<Grading> Function(Uint8List file) grade;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => GradingCubit(grade),
      child: MaterialApp(
        title: 'ProstadeNet',
        debugShowCheckedModeBanner: false,
        theme: _theme,
        home: HomePage(samples: samples, report: report),
      ),
    );
  }
}

const _buttonText = TextStyle(
  fontFamily: 'IBM Plex Sans',
  fontSize: 16,
  letterSpacing: 0,
  fontWeight: FontWeight.w600,
);
const _buttonPadding = EdgeInsets.symmetric(horizontal: 12, vertical: 14);
const _buttonShape = RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(6)));

final _theme = ThemeData(
  fontFamily: 'IBM Plex Sans',
  scaffoldBackgroundColor: paper,
  colorScheme: const ColorScheme.light(
    primary: haematoxylin,
    secondary: eosin,
    surface: paper,
    onSurface: ink,
    outline: line,
  ),
  textTheme: const TextTheme(
    headlineLarge: TextStyle(
      letterSpacing: 0,
      fontSize: 40,
      height: 1.1,
      fontWeight: FontWeight.w600,
    ),
    titleLarge: TextStyle(letterSpacing: 0, fontSize: 20, height: 1.3, fontWeight: FontWeight.w600),
    bodyLarge: TextStyle(letterSpacing: 0, fontSize: 16, height: 1.45),
    bodyMedium: TextStyle(letterSpacing: 0, fontSize: 14, height: 1.45, color: quietInk),
  ).apply(displayColor: ink),
  appBarTheme: const AppBarTheme(
    backgroundColor: paper,
    foregroundColor: ink,
    elevation: 0,
    scrolledUnderElevation: 0,
    centerTitle: false,
    titleTextStyle: TextStyle(
      fontFamily: 'IBM Plex Sans',
      fontSize: 20,
      fontWeight: FontWeight.w600,
      color: ink,
    ),
  ),
  filledButtonTheme: FilledButtonThemeData(
    style: FilledButton.styleFrom(
      padding: _buttonPadding,
      shape: _buttonShape,
      textStyle: _buttonText,
    ),
  ),
  outlinedButtonTheme: OutlinedButtonThemeData(
    style: OutlinedButton.styleFrom(
      padding: _buttonPadding,
      shape: _buttonShape,
      textStyle: _buttonText,
      side: const BorderSide(color: haematoxylin),
    ),
  ),
);
