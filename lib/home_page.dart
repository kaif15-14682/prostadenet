import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'about_page.dart';
import 'app.dart';
import 'content.dart';
import 'grade_scale.dart';
import 'grading_cubit.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.samples, required this.report});

  final List<Sample> samples;
  final TestReport report;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _picker = ImagePicker();

  late final GradingCubit _cubit;

  @override
  void initState() {
    super.initState();
    _cubit = context.read<GradingCubit>();
    unawaited(_start());
  }

  /// Android may close the app while the camera is open. The photo then waits here.
  Future<void> _start() async {
    final lost = (await _picker.retrieveLostData()).file;
    lost == null ? await _gradeSample(widget.samples.first) : await _gradeFile(lost);
  }

  Future<void> _gradeSample(Sample sample) async {
    final data = await rootBundle.load(sample.asset);
    await _cubit.grade(Slide(Uint8List.sublistView(data), sample: sample));
  }

  Future<void> _gradeFile(XFile file) async => _cubit.grade(Slide(await file.readAsBytes()));

  Future<void> _pick(ImageSource source) async {
    try {
      final file = await _picker.pickImage(source: source);
      if (file != null) await _gradeFile(file);
    } on PlatformException catch (error) {
      // A double tap asks twice. The first request still works.
      if (error.code != 'already_active') _cubit.pickerFailed(source);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ProstadeNet'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context)
                .push(MaterialPageRoute<void>(builder: (_) => AboutPage(report: widget.report))),
            child: const Text('About'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: BlocBuilder<GradingCubit, GradingState>(
              builder: (context, state) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      'Research prototype. Not for diagnostic use.',
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _Result(state: state, report: widget.report),
                    ),
                  ),
                  _Choices(
                    samples: widget.samples,
                    chosen: state.slide?.sample,
                    onSample: _gradeSample,
                    onPick: _pick,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The slide, the grade and how far to trust it.
class _Result extends StatelessWidget {
  const _Result({required this.state, required this.report});

  final GradingState state;
  final TestReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final state = this.state;
    final grading = state is GradingDone ? state.grading : null;
    final pathologist = grading == null ? null : state.slide?.sample?.grade;
    final slide = state.slide;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _Glass(
              caption: slide != null && slide.sample == null ? 'Your image' : 'Slide',
              child: slide == null
                  ? null
                  : Image.memory(
                      slide.file,
                      cacheWidth: 800,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => const SizedBox(),
                    ),
            ),
            const SizedBox(width: 12),
            _Glass(
              caption: 'Network input',
              child: grading?.tiles == null ? null : RawImage(image: grading!.tiles),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Semantics(
          liveRegion: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: switch (state) {
              GradingIdle() || GradingRunning() => [
                Text('Grading', style: text.headlineLarge),
                // No spinner: on an emulator it made the grading take 1.7 times as long.
                Text('Analysis on this phone takes a few seconds.', style: text.bodyLarge),
              ],
              GradingFailed(:final problem) => [
                Text('No grade', style: text.headlineLarge),
                Text(switch (problem) {
                  Problem.unreadableImage =>
                    'The file could not be read as an image. Choose a PNG or JPEG.',
                  Problem.noCamera => 'The camera could not be opened. Choose an image instead.',
                  Problem.noImage => 'The image could not be opened. Choose another one.',
                  Problem.networkUnavailable => 'The network cannot run on this phone.',
                }, style: text.bodyLarge),
              ],
              GradingDone(:final grading) => [
                Text('Grade ${grading.grade}', style: text.headlineLarge),
                Text(
                  'Corresponds to ${gradeMeanings[grading.grade]}. '
                  'Confidence: ${percent(grading.scores[grading.grade])}.',
                  style: text.bodyLarge,
                ),
              ],
            },
          ),
        ),
        const SizedBox(height: 16),
        GradeScale(
          scores: grading?.scores ?? const [0, 0, 0, 0, 0, 0],
          grade: grading?.grade,
          pathologist: pathologist,
        ),
        const SizedBox(height: 12),
        if (grading != null && pathologist != null)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: MediaQuery.textScalerOf(context).scale(16) * 1.45,
                child: const Center(child: PathologistMark()),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  grading.grade == pathologist
                      ? 'The pathologist also assigned grade $pathologist.'
                      : 'The pathologist assigned grade $pathologist. '
                            'Difference: ${(grading.grade - pathologist).abs()}.',
                  style: text.bodyLarge,
                ),
              ),
            ],
          )
        else if (grading != null)
          Text(
            'The network assigns a grade to any image and cannot verify that it shows prostate '
            'tissue. It was trained only on scans at about 2\u00A0µm per pixel.',
            style: text.bodyLarge,
          ),
        const SizedBox(height: 8),
        Text(
          'Matched the pathologist on ${percent(report.accuracy)} of '
          '${thousands(report.slides)} test slides excluded from training.',
          style: text.bodyMedium,
        ),
      ],
    );
  }
}

/// An image on white glass with a caption under it.
class _Glass extends StatelessWidget {
  const _Glass({required this.caption, this.child});

  final String caption;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: line),
            ),
            child: Padding(
              padding: const EdgeInsets.all(1),
              child: FittedBox(child: child),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(caption, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

/// The test slides, and the buttons for your own image.
class _Choices extends StatelessWidget {
  const _Choices({
    required this.samples,
    required this.chosen,
    required this.onSample,
    required this.onPick,
  });

  final List<Sample> samples;
  final Sample? chosen;
  final void Function(Sample) onSample;
  final void Function(ImageSource) onPick;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      SizedBox(
        height: 64,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: samples.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => Semantics(
            label: 'Test slide ${i + 1}',
            button: true,
            selected: samples[i] == chosen,
            excludeSemantics: true,
            onTap: () => onSample(samples[i]),
            child: Material(
              color: Colors.white,
              shape: Border.all(
                color: samples[i] == chosen ? haematoxylin : line,
                width: samples[i] == chosen ? 3 : 1,
              ),
              child: InkWell(
                onTap: () => onSample(samples[i]),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Image.asset(samples[i].asset, width: 56, height: 56, cacheWidth: 168),
                ),
              ),
            ),
          ),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
        child: Row(
          children: [
            Expanded(
              child: FilledButton(
                onPressed: () => onPick(ImageSource.gallery),
                child: const Text('Choose image', textAlign: TextAlign.center),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: OutlinedButton(
                onPressed: () => onPick(ImageSource.camera),
                child: const Text('Take photo', textAlign: TextAlign.center),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
