import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'content.dart';

/// The grades from 0 to 5 with a column for how likely the network finds each one,
/// and a marker under the pathologist's answer.
class GradeScale extends StatelessWidget {
  const GradeScale({super.key, required this.scores, this.grade, this.pathologist});

  static const _tallest = 72.0;

  final List<double> scores;
  final int? grade;
  final int? pathologist;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final label = Theme.of(context).textTheme.bodyMedium!;
    final labelHeight = MediaQuery.textScalerOf(context).scale(label.fontSize!) * label.height!;
    final highest = scores.reduce(math.max);
    return Semantics(
      label: [for (final (i, score) in scores.indexed) 'Grade $i, ${percent(score)}'].join('. '),
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (final (i, score) in scores.indexed)
            Expanded(
              child: Column(
                children: [
                  SizedBox(
                    height: labelHeight + 4 + _tallest,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        if (highest > 0)
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(percent(score), style: label),
                          ),
                        const SizedBox(height: 4),
                        AnimatedContainer(
                          duration: still ? Duration.zero : const Duration(milliseconds: 350),
                          curve: Curves.easeOutCubic,
                          height: highest > 0 ? _tallest * score / highest : 0,
                          margin: const EdgeInsets.symmetric(horizontal: 6),
                          color: i == grade ? haematoxylin : const Color(0xFFBFB3DB),
                        ),
                      ],
                    ),
                  ),
                  Container(height: 2, color: ink),
                  const SizedBox(height: 6),
                  Text(
                    '$i',
                    style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      fontWeight: i == grade ? FontWeight.w600 : null,
                      color: i == grade ? haematoxylin : ink,
                    ),
                  ),
                  PathologistMark(visible: i == pathologist),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Small eosin triangle that stands for the pathologist's answer.
class PathologistMark extends StatelessWidget {
  const PathologistMark({super.key, this.visible = true});

  final bool visible;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: const Size(14, 10), painter: visible ? const _Triangle() : null);
}

class _Triangle extends CustomPainter {
  const _Triangle();

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(size.width / 2, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = eosin);
  }

  @override
  bool shouldRepaint(_Triangle oldDelegate) => false;
}
