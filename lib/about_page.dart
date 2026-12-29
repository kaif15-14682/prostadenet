import 'package:material_ui/material_ui.dart';

import 'content.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key, required this.report});

  final TestReport report;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget heading(String value) => Padding(
      padding: const EdgeInsets.only(top: 28, bottom: 6),
      child: Semantics(header: true, child: Text(value, style: text.titleLarge)),
    );
    Widget body(String value) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(value, style: text.bodyLarge),
    );
    Widget result(String value, String meaning) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: MergeSemantics(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: text.titleLarge),
            Text(meaning, style: text.bodyLarge),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('About')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              children: [
                body(
                  'ProstadeNet gives a prostate biopsy a grade from 0 (no cancer) to 5 (most '
                  'aggressive). It grew out of Sheikh Kaif’s BSc thesis at Daffodil International '
                  'University (2025). The thesis network got 36% of the test slides right. This '
                  'version uses a larger network that reads the tissue close up.',
                ),
                body(
                  'This is a research demo. Never use it to make a decision about anyone’s health.',
                ),
                heading('How it was tested'),
                body(
                  'On ${thousands(report.slides)} biopsies kept out of training. Slides that look like '
                  'one of them were kept out of training too.',
                ),
                result(
                  '${percent(report.accuracy)} (${percent(report.low)} to ${percent(report.high)})',
                  'Same grade as the pathologist. The range is the 95% margin.',
                ),
                result(percent(report.withinOne), 'Within one grade of the pathologist.'),
                result(
                  percent(report.guessing),
                  'What you would get by always guessing the commonest grade.',
                ),
                result(
                  report.kappa.toStringAsFixed(2),
                  'Agreement with pathologists (quadratic kappa). 1 is perfect and 0 is chance.',
                ),
                heading('What it cannot do'),
                body(
                  'It only knows scans where one pixel is about 2 µm wide, like the test slides. At '
                  'another zoom it still gives a grade, and may sound sure of it, but do not trust it.',
                ),
                body(
                  'It learned from two hospitals and was tested on the same two. It may do worse on '
                  'slides from anywhere else.',
                ),
                body(
                  'It may also do worse on new patients. The slides come from 2,113 patients, about '
                  'five each, and the public files do not say which belong together. So most patients '
                  'in the test probably have other slides in training.',
                ),
                heading('Your images'),
                body(
                  'Everything runs on this phone. The app has no internet permission, so nothing you open can leave it.',
                ),
                heading('Where the slides come from'),
                body(
                  'The PANDA challenge, by Radboud University Medical Center and Karolinska '
                  'Institutet. The slides are shared under CC BY-NC-SA 4.0 '
                  '(creativecommons.org/licenses/by-nc-sa/4.0). These are copies at a quarter of the '
                  'full width and height.',
                ),
                body(
                  'Bulten, W. and others. Artificial intelligence for diagnosis and Gleason grading '
                  'of prostate cancer: the PANDA challenge. Nature Medicine 28, 154–163 (2022).',
                ),
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton(
                    onPressed: () =>
                        showLicensePage(context: context, applicationName: 'ProstadeNet'),
                    child: const Text('Open-source licences'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
