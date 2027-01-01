import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/models/ai_chat.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/ask/controllers/ask_controller.dart';

/// Every text of the Ask tab.
abstract final class AskCopy {
  static const String title = 'Ask';
  static const String newChat = 'New chat';
  static const String pastChats = 'Past chats';

  static const String welcome = 'Ask about your own data';
  static const String welcomeLine =
      'Answers come from your recovery, sleep, heart and workouts.';
  static String starter(AskStarter starter) => switch (starter) {
    AskStarter.lowRecovery => 'What pulled my recovery down today?',
    AskStarter.goodRecovery => 'Am I ready for a hard workout today?',
    AskStarter.shortSleep => "How is last night's short sleep affecting me?",
    AskStarter.recentWorkout => 'How hard was my last workout on my body?',
    AskStarter.weekChange => 'What changed most in my body this week?',
    AskStarter.bestDays => 'What do my best recovery days have in common?',
    AskStarter.fitness => 'Is my fitness improving this month?',
    AskStarter.tonight => 'What should I do differently tonight?',
  };
  static const String caution =
      'AI can be wrong. It does not give medical advice.';

  static const String hint = 'Ask a question';
  static const String send = 'Send';
  static const String stop = 'Stop';
  static const String stopping = 'Stopping';
  static const String sending = 'Sending';
  static String count(int used, int most) => '$used / $most';

  static const String thinking = 'Thinking';

  /// The line for the data being read. The server's label starts a sentence,
  /// so its first letter turns small here, but not in a name such as HRV.
  static String reading(AiSource source) {
    final label = source.label;
    final name =
        label.length > 1 && label[1] == label[1].toUpperCase() || label.isEmpty
        ? label
        : '${label[0].toLowerCase()}${label.substring(1)}';
    return 'Reading $name';
  }

  static String basedOn(int sources) => 'Based on $sources readings';

  static const String copyAnswer = 'copy the answer';
  static const String copied = 'Answer copied';
  static const String retry = 'Retry';
  static const String openSettings = 'Open AI settings';
  static const String tryAgain = 'Try again';

  static const String usingPlan = 'Using ChatGPT plan';
  static const String manageUsage = 'Manage usage';

  /// The limit can be the plan's or one set for this app, so it does not say
  /// which.
  static const String planLimit = 'You reached a usage limit in ChatGPT.';

  static const String stopped = 'You stopped this answer.';
  static const String connectionLost =
      'Connection lost. Your server keeps writing the answer.';
  static const String checkAgain = 'Check again';

  static const String chatNotLoaded = 'This chat did not load';

  static const String offlineTitle = "You're offline";
  static const String offlineSub = 'Showing saved copy';

  /// The codes that only a change in You › AI can fix.
  static const Set<String> settingsCodes = {
    'ai_key_rejected',
    'ai_no_credit',
    'ai_model_not_found',
    'ai_no_tools',
    'ai_sign_in_needed',
  };

  /// Why an answer failed.
  static String answerFailed(String? code) => switch (code) {
    'ai_unreachable' => 'Your server could not reach the AI service.',
    'ai_key_rejected' => 'The AI service refused your key.',
    'ai_model_not_found' => 'The AI service does not have this model.',
    'ai_no_tools' => 'This model cannot read your data. Choose another one.',
    'ai_rate_limited' => 'The AI service is busy. Try again in a minute.',
    'ai_no_credit' => 'There is no credit left at the AI service.',
    'ai_timeout' => 'The answer took too long.',
    'ai_sign_in_needed' => 'Your ChatGPT sign-in has ended. Sign in again.',
    'ai_interrupted' => 'Your server restarted before the answer was done.',
    _ => 'The answer could not be finished.',
  };

  /// Why a question, a retry or a stop did not get through.
  static String problem(Object error) {
    if (error is ApiException) {
      switch (error.code) {
        case 'ai_daily_limit':
          return 'That was the last of 100 answers for today. '
              'You can ask again tomorrow.';
        case 'ai_busy':
          return 'This chat already has an answer on its way.';
        case 'ai_off':
          return gateOffTitle;
        case 'ai_not_set_up':
          return gateSetUpTitle;
      }
      if (error.type == ApiFailureType.conflict) {
        return 'Your server did not take this. Try again.';
      }
    }
    return friendlyError(error).message;
  }

  static const String gateSetUpTitle = 'AI is not enabled';
  static const String gateSetUpLine =
      'Connect an AI service to ask questions about your own data.';
  static const String setUp = 'Set it up';
  static const String gateKeyTitle = 'Enter your key again';
  static const String gateKeyLine =
      'Your server can no longer read the key it saved.';
  static const String gateSignInTitle = 'Sign in to ChatGPT again';
  static const String gateSignInLine = 'The sign-in on your server has ended.';
  static const String gateOffTitle = 'AI is turned off';
  static const String gateOffLine = 'Turn it on to ask questions.';
  static const String gateOldTitle = 'Update your server to use AI';
  static const String gateOldLine = 'This server version does not have it yet.';
  static const String gateOfflineLine = 'Your server cannot be reached now.';
  static const String gateFailedTitle = 'Ask did not load';

  static const String noChats = 'No past chats yet.';
  static const String chatsNotLoaded = 'Your past chats did not load.';
  static const String close = 'Close';
  static const String deleteAll = 'Delete all chats';
  static String deleteOne(String title) => 'Delete chat: $title';
  static const String deleteOneTitle = 'Delete this chat?';
  static const String deleteAllTitle = 'Delete all chats?';
  static const String deleteBody =
      'It is removed from your server and this phone.';
  static const String deleteAllBody =
      'They are removed from your server and this phone.';
  static const String delete = 'Delete';
  static const String deleting = 'Deleting';
  static const String keep = 'Keep';
  static const String notDeleted = 'It was not deleted. Try again.';
}
