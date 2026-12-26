import 'package:heliolytics/core/utils/error_messages.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/modules/ai_settings/controllers/ai_settings_controller.dart';

/// The words of You > AI.
abstract final class AiSettingsCopy {
  static const String title = 'AI';

  // Page states.
  static const String caption = 'AI';
  static const String notLoaded = 'Not loaded';
  static const String tryAgain = 'Try again';
  static const String retry = 'Retry';
  static const String offlineTitle = 'Could not refresh';
  static const String offlineSub = 'Showing what this phone last read';
  static const String tooOldTitle = 'Update your server';
  static const String tooOldBody =
      'This server does not have AI yet. Run ./heliolytics update on it, then '
      'open this page again.';

  // Form.
  static const String unsetTitle = 'AI is not enabled';
  static const String unsetBody =
      'Ask questions about your own data. A service you choose writes the '
      'answers.';
  static const String changeTitle = 'Change the service';
  static const String changeBody =
      'The saved one stays until the new one passes the test.';
  static const String unreadableTitle = 'Enter the key again';
  static const String unreadableBody =
      'The server can no longer read the saved key, which happens after a '
      'restore or a new database password.';
  static const String unreadablePlanTitle = 'Sign in again';
  static const String unreadablePlanBody =
      'The server can no longer read your ChatGPT sign-in, which happens after '
      'a restore or a new database password.';
  static const String service = 'Service';
  static const String address = 'Address';
  static const String addressHint = 'https://ai.example.com/v1';
  static const String addressInvalid =
      'Use a full address that starts with https://. Plain http works only on '
      'your own network.';
  static const String key = 'Key';
  static const String keyHint = 'Paste the key';
  static const String keyOptionalHint = 'Only if it needs one';
  static const String show = 'Show';
  static const String hide = 'Hide';
  static String storedKey(String hint) => 'Saved, ends in $hint';
  static const String model = 'Model';
  static const String modelHint = 'Type or load a model';
  static const String loadModels = 'Load models';
  static const String loadingModels = 'Loading models';
  static const String chooseModel = 'Choose a model';
  static const String searchModels = 'Search models';
  static const String clearSearch = 'Clear search';
  static const String noModels = 'No model matches.';
  static const String emptyModels =
      'The service lists no models. Type the name by hand.';
  static const String advanced = 'Advanced';
  static const String headersBody =
      'Extra headers for a service that needs more than a key.';
  static String storedHeaders(List<String> names) =>
      'Saved: ${names.join(', ')}';
  static const String removeHeaders = 'Remove saved';
  static const String headerName = 'Header';
  static const String headerNameHint = 'X-Team';
  static const String headerValue = 'Value';
  static const String headerValueHint = 'Its value';
  static const String addHeader = 'Add header';
  static const String removeHeader = 'Remove header';
  static const String testAndSave = 'Test and save';
  static const String testing = 'Testing';
  static const String testNote =
      'The test sends made-up data, not yours. It can take 45 seconds.';
  static const String cancel = 'Cancel';

  // Where the data goes.
  static const String destinationUnknown =
      'Type the address to see where your health data goes.';

  static String willGo(AiDestination destination, String? host) =>
      switch (destination) {
        AiDestination.unknown => destinationUnknown,
        AiDestination.outside => 'Your health data will go to $host.',
        AiDestination.ownRelay =>
          'Your health data will go to your own machine at $host. If that '
              'uses an outside service, the data goes there too.',
        AiDestination.ownMachine =>
          'Your health data stays with your own machine at $host.',
      };

  static String goes(AiDestination destination, String host) =>
      switch (destination) {
        AiDestination.unknown ||
        AiDestination.outside => 'Your health data goes to $host.',
        AiDestination.ownRelay =>
          'Your health data goes to your own machine at $host. If that uses '
              'an outside service, the data goes there too.',
        AiDestination.ownMachine =>
          'Your health data stays with your own machine at $host.',
      };

  // The test.
  static const String testPassed = 'The test passed';
  static const String testFailed = 'The test failed';
  static const String nothingSaved = 'Nothing was saved.';
  static const String connected = 'Connected';
  static const String modelFound = 'Model found';
  static const String streams = 'Shows answers as it writes';
  static const String tools = 'Can read your data';
  static const String passed = 'Passed';
  static const String failed = 'Failed';
  static const String notTried = 'Not tried';

  // Set up.
  static const String ai = 'AI';
  static const String aiSub = 'Answers questions about your data';
  static const String briefs = 'Briefs';
  static const String briefsSub = 'Short notes written after a sync';
  static const String briefsPlanSub =
      'Uses your ChatGPT plan in the background after each sync.';
  static const String host = 'Host';
  static const String testAgain = 'Test again';
  static const String change = 'Change';
  static const String remove = 'Remove';
  static const String removing = 'Removing';
  static const String removeTitle = 'Remove the AI service?';
  static const String removeBody =
      'The key is erased from your server and AI turns off. Your chats stay.';
  static const String removePlanBody =
      'Your ChatGPT sign-in is erased from your server and AI turns off. Your '
      'chats stay. You can also disconnect Heliolytics in ChatGPT settings.';
  static const String keep = 'Keep';

  // ChatGPT.
  static const String planTitle = 'Use your ChatGPT plan';
  static const String planBody =
      'Eligible AI requests use your ChatGPT plan or credits. Heliolytics '
      'charges nothing.';
  static const String continueWithChatGpt = 'Continue with ChatGPT';
  static const String opening = 'Opening the browser';
  static const String waiting = 'Finish signing in in your browser';
  static const String waitingBody =
      'Then come back here, even if the browser page keeps loading. If you '
      'closed it, cancel and start again. The page waits for 10 minutes.';
  static const String finishing = 'Signing in';
  static const String signedInAs = 'Signed in as';
  static const String lastSignedInAs = 'Last signed in as';
  static const String signedIn = 'Signed in to ChatGPT';
  static const String signOut = 'Sign out';
  static const String signingOut = 'Signing out';
  static const String signOutNote =
      'To use another account, sign out first. To end access on their side '
      'too, disconnect Heliolytics in ChatGPT settings.';
  static const String needsSignIn = 'ChatGPT needs you to sign in again';
  static const String needsSignInBody =
      'AI cannot answer until you do. Your settings are kept.';
  static const String usingPlan = 'Using ChatGPT plan';
  static const String manageUsage = 'Manage usage';
  static const String welcomeTitle = "You're using your ChatGPT plan";
  static const String welcomeBody =
      'What you ask here counts against your plan. You can manage usage in '
      'ChatGPT settings.';
  static const String gotIt = 'Got it';

  /// [renewing] is true while an earlier account is still kept: only that one
  /// can sign in again.
  static String signInFailure(
    Object error, {
    bool offline = false,
    bool renewing = false,
  }) {
    if (error is ChatGptSignInException) {
      return switch (error.problem) {
        ChatGptProblem.notSignedIn when renewing =>
          'Not signed in. Use the same account, or sign out first.',
        ChatGptProblem.notSignedIn => 'Not signed in. You can try again.',
        ChatGptProblem.unconfirmed =>
          'Your server did not confirm the sign-in. Try again.',
        ChatGptProblem.interrupted =>
          'Android stopped the app before the sign-in was done. Try again.',
        ChatGptProblem.timedOut =>
          'The browser did not come back in 10 minutes. Try again.',
        ChatGptProblem.noBrowser => 'No browser could be opened on this phone.',
      };
    }
    if (error is ApiException &&
        const {
          'ai_unreachable',
          'ai_failed',
          'ai_timeout',
          'ai_rate_limited',
        }.contains(error.code)) {
      return 'ChatGPT did not finish the sign-in. Try again.';
    }
    return failure(error, offline: offline);
  }

  // Claude.
  static const String claudeTitle = 'Use it from Claude';
  static const String claudeBody =
      'Claude on your computer can read the same data from your server. Run '
      'this on the server. It works without a service above.';
  static const String claudeCommand = './heliolytics connect Claude';
  static const String copy = 'Copy';
  static const String copied = 'Copied';

  /// One plain sentence for a failure code of the server; null for a code
  /// this version does not know.
  static String? problem(String? code) => switch (code) {
    'ai_unreachable' =>
      'Your server could not reach that address. Check it and that the '
          'service is running.',
    'ai_key_rejected' => 'The service refused the key.',
    'ai_model_not_found' => 'The service does not have this model.',
    'ai_no_tools' => 'This model cannot read your data. Pick another one.',
    'ai_rate_limited' =>
      'The service is limiting requests. Wait a little and try again.',
    'ai_no_credit' => 'The account at the service has no credit left.',
    'ai_timeout' => 'The service took too long to answer.',
    'ai_sign_in_needed' => 'Sign in to ChatGPT again.',
    'ai_interrupted' => 'The answer stopped halfway. Try again.',
    'ai_failed' =>
      'The service answered with something Heliolytics could not use.',
    'ai_bad_address' =>
      'Your server does not accept this address. Use https://, or http:// for '
          'a machine on your own network.',
    'ai_not_set_up' => 'Set up a service first.',
    _ => null,
  };

  static const String planLimited = 'You reached a usage limit in ChatGPT.';

  static const String planUnreachable =
      'Your server could not reach ChatGPT. Try again in a moment.';

  static String checkProblem(AiChecks checks, {required bool onPlan}) =>
      (onPlan ? _planProblem(checks.code) : problem(checks.code)) ??
      'The service did not pass the test.';

  static String? _planProblem(String? code) => switch (code) {
    'ai_rate_limited' => planLimited,
    'ai_unreachable' => planUnreachable,
    _ => problem(code),
  };

  static String failure(
    Object error, {
    bool offline = false,
    bool onPlan = false,
  }) {
    if (error is ApiException) {
      final known = onPlan ? _planProblem(error.code) : problem(error.code);
      if (known != null) return known;
    }
    if (offline) return 'This phone is offline. Try again when it is back.';
    return friendlyError(error).message;
  }
}
