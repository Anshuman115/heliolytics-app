/// The words the Help screen puts around its numbers.
abstract final class HelpCopy {
  static const String title = 'Help';
  static const String faqTitle = 'FAQ';

  // Read the dots.
  static const String dotsTitle = 'Read the dots';
  static const String dotsSub = 'One dot a day. Thirty days.';
  static const String good = 'Good';
  static const String goodSub = 'Recovered';
  static const String fair = 'Fair';
  static const String fairSub = 'Steady';
  static const String low = 'Low';
  static const String lowSub = 'Needs rest';
  static const String today = 'Today';
  static const String todaySub = 'Still counting';
  static const String pending = 'Pending';
  static const String pendingSub = 'Scoring soon';
  static const String empty = 'Empty';
  static const String emptySub = 'No data';
  static const String faqRow = 'FAQ';
  static const String issuesRow = 'GitHub Issues';

  // FAQ list.
  static String get answersChip =>
      questions.length == 1 ? '1 answer' : '${questions.length} answers';

  /// The questions that have an answer, in [answers] order.
  static const List<String> questions = ['Why is today a ring?'];

  /// The answer OpenPencil draws for the first question.
  static const String ringAnswer =
      'A ring means fair: a steady day. Filled is good, pale is low. Today glows until sleep is scored.';

  static const List<String> answers = [ringAnswer];

  /// The answer text for [index].
  static String answerFor(int index) => answers[index];

  static const String answerCaption = 'ANSWER';
  static const String ringNote = 'a ring is fair';

  /// The question the answer frame draws.
  static String questionAt(int index) => index >= 0 && index < questions.length
      ? questions[index]
      : questions.first;
}
