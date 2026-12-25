import 'package:get/get.dart';
import 'package:url_launcher/url_launcher.dart';

/// The Help states OpenPencil draws.
enum HelpState { readTheDots, faqList, anAnswer }

/// You and settings, Help: the dots guide, the bundled FAQ and the way to the
/// issues page.
class HelpController extends GetxController {
  HelpController({Future<bool> Function(Uri uri)? launch})
    : _launch = launch ?? _launchExternal;

  static final Uri issues = Uri.https(
    'github.com',
    '/Anshuman115/heliolytics-app/issues',
  );

  static Future<bool> _launchExternal(Uri uri) =>
      launchUrl(uri, mode: LaunchMode.externalApplication);

  final Future<bool> Function(Uri uri) _launch;
  final Rx<HelpState> _page = HelpState.readTheDots.obs;
  final RxInt _answerIndex = 0.obs;

  HelpState get state => _page.value;

  /// The FAQ entry the answer frame shows; the questions and answers
  /// themselves are bundled copy for the view.
  int get answerIndex => _answerIndex.value;

  Future<void> openIssues() => _launch(issues);

  void openFaq() {
    _page.value = HelpState.faqList;
  }

  void openAnswer(int index) {
    _answerIndex.value = index;
    _page.value = HelpState.anAnswer;
  }

  /// One step back: an answer returns to the FAQ list, the list returns to the
  /// dots guide.
  void back() {
    _page.value = _page.value == HelpState.anAnswer
        ? HelpState.faqList
        : HelpState.readTheDots;
  }
}
