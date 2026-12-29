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
                  'ProstadeNet assigns an ISUP grade to prostate histopathological images, from 0 (no '
                  'cancer) to 5 (most aggressive). It builds on Sheikh Kaif’s '
                  'BSc research at Daffodil International University (2025). The research model '
                  'graded 36% of the test slides correctly. This version uses a larger network that '
                  'analyses the tissue at higher resolution.',
                ),
                body(
                  'This is a research prototype. Never use it to make a decision about anyone’s health.',
                ),
                heading('Evaluation'),
                body(
                  'Evaluated on ${thousands(report.slides)} slides excluded from training. Slides that '
                  'resemble one of them were also excluded.',
                ),
                result(
                  '${percent(report.accuracy)} (${percent(report.low)} to ${percent(report.high)})',
                  'Same grade as the pathologist. The range is the 95% confidence interval.',
                ),
                result(percent(report.withinOne), 'Within one grade of the pathologist.'),
                result(
                  percent(report.guessing),
                  'Baseline: always predicting the most common grade.',
                ),
                result(
                  report.kappa.toStringAsFixed(2),
                  'Agreement with pathologists (quadratic weighted kappa). 1 is perfect and 0 is chance.',
                ),
                heading('Limitations'),
                body(
                  'The network was trained only on scans at about 2\u00A0µm per pixel, like the test slides. '
                  'At other magnifications it still assigns a grade, and may do so with high '
                  'confidence, but do not rely on it.',
                ),
                body(
                  'Training and test slides come from the same two hospitals. Performance may be lower '
                  'on slides from elsewhere.',
                ),
                body(
                  'Performance may also be lower on new patients. The slides come from 2,113 patients, '
                  'about five each, and the public files do not state which slides belong to the same '
                  'patient. Most patients in the test set probably have other slides in the training '
                  'set.',
                ),
                heading('Privacy'),
                body(
                  'All processing runs on this phone. The app has no internet permission, so it cannot '
                  'send your images anywhere.',
                ),
                heading('Data source'),
                body(
                  'The PANDA challenge, by Radboud University Medical Center and Karolinska '
                  'Institutet. The slides are shared under CC BY-NC-SA 4.0 '
                  '(creativecommons.org/licenses/by-nc-sa/4.0). These are copies at a quarter of the '
                  'full width and height.',
                ),
                body(
                  'Bulten, W. et al. Artificial intelligence for diagnosis and Gleason grading '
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
