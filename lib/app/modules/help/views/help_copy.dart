import 'package:heliolytics/app/data/models/feedback.dart';

/// The words the Help screen puts around its numbers.
abstract final class HelpCopy {
  static const String title = 'Help';
  static const String faqTitle = 'FAQ';
  static const String feedbackTitle = 'Feedback';
  static const String separator = ' · ';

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
  static const String feedbackRow = 'Send feedback';

  // FAQ list.
  static const String answersChip = '6 answers';
  static const String searchHint = 'Search help';

  /// The six questions, in OpenPencil's order. Only the first has answer text in
  /// OpenPencil; the rest are questions the owner still has to answer.
  static const List<String> questions = [
    'Why is today a ring?',
    'What does recovery mean?',
    'Why is my sleep score low?',
    'How does the strap sync?',
    "Does it need my phone's GPS?",
    'Where is my data kept?',
  ];

  /// The answer OpenPencil draws for the first question.
  static const String ringAnswer =
      'A ring means fair: a steady day. Filled is good, pale is low. Today glows until sleep is scored.';

  /// The answer under a question OpenPencil draws no text for yet.
  static const String noAnswerYet = '';

  /// The answer text for [index]; empty until the owner supplies it.
  static String answerFor(int index) => switch (index) {
    0 => ringAnswer,
    _ => noAnswerYet,
  };

  static const String answerCaption = 'ANSWER';
  static const String ringNote = 'a ring is fair';

  // Feedback sent.
  static const String sentWord = 'Thanks';
  static const String sentChip = 'sent';
  static const String sentSub = 'We read every note';
  static const String yourNote = 'YOUR NOTE';
  static const String logAttached = 'Log attached';
  static const String sentNote = 'we read every one';
  static const String done = 'Done';
  static const String toastSent = 'Feedback sent';

  // Feedback form.
  static const String formWord = 'Tell us';
  static const String formSub = 'A bug, an idea or hello';
  static const String bug = 'Bug';
  static const String idea = 'Idea';
  static const String hello = 'Hello';
  static const String attachLog = 'Attach app log';
  static const String attachLogSub = 'No health data inside';
  static const String send = 'Send';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';

  // Send failed.
  static const String failedWord = "Couldn't send";
  static const String failedSub = 'Saved here to resend';

  /// The kind chip word, such as `Idea`.
  static String kindLabel(FeedbackKind kind) => switch (kind) {
    FeedbackKind.bug => bug,
    FeedbackKind.idea => idea,
    FeedbackKind.hello => hello,
  };

  /// The kind's segment word.
  static String kindSegment(FeedbackKind kind) => kindLabel(kind);

  /// The counter word, such as `38 / 500`.
  static String counter(int length, int max) => '$length / $max';

  /// `Thanks` with its `sent` chip, for the sent frame's hero word.
  static String sentHeroWord() => sentWord;

  /// The question the answer frame draws.
  static String questionAt(int index) => index >= 0 && index < questions.length
      ? questions[index]
      : questions.first;
}
