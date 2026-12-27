import 'dart:async';

import 'package:get/get.dart';

import 'package:heliolytics/core/haptics/app_haptics.dart';
import 'package:heliolytics/core/logging/app_logger.dart';
import 'package:heliolytics/data/models/ai_settings.dart';
import 'package:heliolytics/data/services/ai/ai_address.dart';
import 'package:heliolytics/data/services/ai/ai_settings_service.dart';
import 'package:heliolytics/data/services/ai/chatgpt_sign_in_service.dart';
import 'package:heliolytics/data/services/api/api_exception.dart';
import 'package:heliolytics/data/services/api/connectivity_state.dart';

enum AiPageState {
  loading,

  /// The server has no AI yet.
  serverTooOld,
  loadFailed,

  /// Nothing is saved, the owner changes it, or the key must be typed again.
  form,

  /// A service is saved.
  setUp,
}

/// The one thing the page waits for. The form takes no edits meanwhile.
enum AiWork { loadingModels, saving, testing, switching, removing, signingOut }

/// Where the owner's data goes with the service on the page.
enum AiDestination {
  /// The address is empty or not one the server can use.
  unknown,

  /// A machine that is not the owner's, as far as the address tells.
  outside,

  /// The owner's own machine, which may pass the data on.
  ownRelay,

  /// The owner's own machine, which runs the model itself.
  ownMachine,
}

/// One extra header as typed.
typedef AiHeader = ({String name, String value});

/// You > AI: picks the service that answers, tests it and saves it on the
/// server.
///
/// The key lives here only while the form is open. It is never logged, and
/// saving or leaving clears it.
class AiSettingsController extends GetxController {
  AiSettingsController({
    required AiSettingsService ai,
    required ChatGptSignInService chatGpt,
    required ConnectivityState connectivity,
  }) : _ai = ai,
       _chatGpt = chatGpt,
       _connectivity = connectivity;

  /// Where a ChatGPT plan's requests go.
  static const String chatGptHost = 'api.openai.com';

  final AiSettingsService _ai;
  final ChatGptSignInService _chatGpt;
  final ConnectivityState _connectivity;

  /// Why the last read of the settings failed; null after one that worked.
  final Rxn<Object> loadFailure = Rxn<Object>();

  /// The owner opened the form over a saved service.
  final RxBool changing = false.obs;

  final Rxn<AiWork> work = Rxn<AiWork>();

  /// What the last test found; null before one and after an edit.
  final Rxn<AiChecks> checks = Rxn<AiChecks>();

  /// Why the last action failed without a test result.
  final Rxn<Object> failure = Rxn<Object>();

  /// Why the last ChatGPT sign-in failed.
  final Rxn<Object> signInFailure = Rxn<Object>();

  final RxString serviceId = ''.obs;
  final RxString address = ''.obs;
  final RxString key = ''.obs;
  final RxBool keyHidden = true.obs;
  final RxString model = ''.obs;

  /// The models of the service on the page, once loaded.
  final RxList<AiModel> models = <AiModel>[].obs;

  /// The service answered that it lists no models.
  final RxBool noModels = false.obs;

  final RxBool advancedOpen = false.obs;

  /// The headers as typed. The stored ones are used while this is not
  /// [headersEdited].
  final RxList<AiHeader> headers = <AiHeader>[].obs;
  final RxBool headersEdited = false.obs;

  AiSettings? get settings => _ai.settings.value;

  bool get offline => _connectivity.offline.value;

  AiPageState get state {
    final current = settings;
    if (current == null) {
      return switch (loadFailure.value) {
        null => AiPageState.loading,
        AiServerTooOld() => AiPageState.serverTooOld,
        _ => AiPageState.loadFailed,
      };
    }
    if (current.service == null || changing.value || !current.keyReadable) {
      return AiPageState.form;
    }
    return AiPageState.setUp;
  }

  /// The services the owner can pick, with the ChatGPT sign-in last.
  List<AiService> get services => [
    ...?settings?.services,
    const AiService(
      id: chatGptServiceId,
      name: 'ChatGPT',
      baseUrl: '',
      needsKey: false,
    ),
  ];

  /// The service picked in the form.
  AiService get service =>
      services.firstWhere((service) => service.id == serviceId.value);

  bool get picksChatGpt => serviceId.value == chatGptServiceId;

  /// The name of the saved service. A server update may drop a service from
  /// its list, so the id stands in for a missing name.
  String get savedServiceName {
    final id = settings?.service;
    for (final service in services) {
      if (service.id == id) return service.name;
    }
    return id ?? '';
  }

  /// The server uses its stored key and headers only for the service and
  /// address it has them for.
  bool get _matchesSaved {
    final current = settings;
    return current != null &&
        current.keyReadable &&
        current.service == serviceId.value &&
        AiAddress.same(current.baseUrl, address.value);
  }

  /// The end of the stored key, while the form still points where that key
  /// belongs.
  String? get storedKeyHint => _matchesSaved ? settings?.keyHint : null;

  /// The stored headers that a save would keep.
  List<String> get storedHeaders => _matchesSaved && !headersEdited.value
      ? settings?.headerNames ?? const []
      : const [];

  bool get addressInvalid =>
      !picksChatGpt &&
      address.value.trim().isNotEmpty &&
      AiAddress.parse(address.value) == null;

  /// The host that will get the data; null while the address has none.
  String? get host =>
      picksChatGpt ? chatGptHost : AiAddress.parse(address.value)?.host;

  AiDestination get destination => picksChatGpt
      ? AiDestination.outside
      : _destination(serviceId.value, address.value, model.value);

  AiDestination get savedDestination {
    final current = settings;
    if (current == null || current.usesChatGpt) return AiDestination.outside;
    return _destination(
      current.service ?? '',
      current.baseUrl ?? '',
      current.model ?? '',
    );
  }

  /// A private address proves whose machine is asked, not that the machine
  /// answers by itself: a gateway passes the question on, and so does Ollama
  /// for its cloud models.
  static AiDestination _destination(String id, String raw, String model) {
    final address = AiAddress.parse(raw);
    if (address == null) return AiDestination.unknown;
    if (!address.isPrivate) return AiDestination.outside;
    final answersItself =
        id == 'ollama' && !model.trim().toLowerCase().endsWith('cloud');
    return answersItself ? AiDestination.ownMachine : AiDestination.ownRelay;
  }

  bool get chatGptReady {
    final account = settings?.chatgpt;
    return account != null && account.signedIn && !account.needsSignIn;
  }

  /// Whether the form points at a service that can be asked something.
  bool get canConnect {
    if (work.value != null) return false;
    if (picksChatGpt) return chatGptReady;
    return AiAddress.parse(address.value) != null &&
        (!service.needsKey ||
            key.value.trim().isNotEmpty ||
            storedKeyHint != null);
  }

  bool get canSave => canConnect && model.value.trim().isNotEmpty;

  /// The form holds something the owner would have to type again.
  bool get dirty {
    if (state != AiPageState.form) return false;
    if (key.value.isNotEmpty || headersEdited.value) return true;
    final (wasAddress, wasModel) = _startOf(serviceId.value);
    return address.value.trim() != wasAddress || model.value.trim() != wasModel;
  }

  /// The last action hit a limit at the service.
  bool get limited {
    final failed = failure.value;
    final code = failed is ApiException ? failed.code : checks.value?.code;
    return code == 'ai_rate_limited';
  }

  Rx<ChatGptStep> get signInStep => _chatGpt.step;

  bool get signingIn => signInStep.value != ChatGptStep.idle;

  /// The owner has not been told yet that this ChatGPT account pays for what
  /// is asked here.
  bool get owesWelcome =>
      chatGptReady &&
      !signingIn &&
      (picksChatGpt || (settings?.usesChatGpt ?? false)) &&
      !_chatGpt.welcomed;

  Worker? _firstRead;

  @override
  void onInit() {
    super.onInit();
    if (settings != null) _startForm();
    // The first read may be another page's.
    _firstRead = ever<AiSettings?>(_ai.settings, (_) {
      if (serviceId.value.isEmpty) _startForm();
    });
    unawaited(load());
  }

  Future<void> load() async {
    loadFailure.value = null;
    try {
      await _ai.refreshSettings();
      if (isClosed) return;
      if (!dirty && work.value == null && !signingIn) _startForm();
      if (_chatGpt.takeInterrupted() && !chatGptReady) _showInterrupted();
    } catch (error) {
      if (isClosed) return;
      _log('AI settings read failed', error);
      loadFailure.value = error;
    }
  }

  /// Goes back to where the owner was when Android stopped the app.
  void _showInterrupted() {
    if (!(settings?.usesChatGpt ?? false)) {
      if (state == AiPageState.setUp) changing.value = true;
      _fill(chatGptServiceId);
    }
    signInFailure.value = const ChatGptSignInException(
      ChatGptProblem.interrupted,
    );
  }

  /// Opens the form over the saved service.
  void change() {
    _startForm();
    changing.value = true;
  }

  void cancelChange() {
    changing.value = false;
    _startForm();
  }

  void pickService(String id) {
    if (work.value != null || id == serviceId.value) return;
    AppHaptics.selection();
    _chatGpt.cancel();
    _fill(id);
  }

  void setAddress(String value) {
    address.value = value;
    _edited(connection: true);
  }

  void setKey(String value) {
    key.value = value;
    _edited(connection: true);
  }

  void setModel(String value) {
    model.value = value;
    _edited();
  }

  void hideKey() => keyHidden.value = true;

  /// Starts a new set of headers, which replaces the stored one.
  void addHeader() {
    headersEdited.value = true;
    headers.add((name: '', value: ''));
    _edited(connection: true);
  }

  void setHeader(int index, AiHeader header) {
    headers[index] = header;
    _edited(connection: true);
  }

  void removeHeader(int index) {
    headers.removeAt(index);
    _edited(connection: true);
  }

  /// Drops the stored headers with the next save.
  void clearStoredHeaders() {
    headersEdited.value = true;
    _edited(connection: true);
  }

  /// Reads the models of the service in the form. True when there are some to
  /// pick from.
  Future<bool> loadModels() async {
    if (!canConnect) return false;
    if (models.isNotEmpty) return true;
    final loaded = await _run(
      AiWork.loadingModels,
      () => _ai.models(_connection),
    );
    if (loaded == null || isClosed) return false;
    models.assignAll(loaded);
    noModels.value = loaded.isEmpty;
    return loaded.isNotEmpty;
  }

  /// Tests what the form holds. The server saves it only when every check
  /// passed; otherwise the form keeps all of it.
  Future<void> save() async {
    if (!canSave) return;
    final result = await _run(
      AiWork.saving,
      () => _ai.save(_connection, model.value.trim()),
    );
    if (result == null || isClosed) return;
    checks.value = result.checks;
    _noteEnded(result.checks.code);
    if (!result.saved) return;
    changing.value = false;
    _startForm(keepChecks: true);
  }

  /// Tests the saved service again.
  Future<void> test() async {
    if (work.value != null) return;
    final found = await _run(AiWork.testing, _ai.test);
    if (found == null || isClosed) return;
    checks.value = found;
    _noteEnded(found.code);
  }

  Future<void> setEnabled(bool value) => _switch(enabled: value);

  Future<void> setBriefs(bool value) => _switch(briefs: value);

  Future<void> _switch({bool? enabled, bool? briefs}) async {
    if (work.value != null) return;
    await _run(
      AiWork.switching,
      () => _ai.setSwitches(enabled: enabled, briefs: briefs),
    );
  }

  /// Erases the saved service and its key on the server.
  Future<void> remove() async {
    if (work.value != null) return;
    _chatGpt.cancel();
    final removed = await _run(AiWork.removing, () async {
      await _ai.remove();
      return true;
    });
    if (removed == null || isClosed) return;
    changing.value = false;
    _startForm();
  }

  /// Signs in to ChatGPT in the browser. True when an account is connected.
  Future<bool> signIn() async {
    if (work.value != null) return false;
    signInFailure.value = null;
    failure.value = null;
    checks.value = null;
    try {
      final done = await _chatGpt.signIn();
      if (done && !isClosed) _clearModels();
      return done;
    } catch (error) {
      if (isClosed) return false;
      _log('ChatGPT sign in failed', error);
      signInFailure.value = error;
      return false;
    }
  }

  void cancelSignIn() => _chatGpt.cancel();

  Future<void> markWelcomed() => _chatGpt.markWelcomed();

  Future<void> signOut() async {
    if (work.value != null) return;
    _chatGpt.cancel();
    await _run(AiWork.signingOut, () async {
      await _ai.signOutChatGpt();
      return true;
    });
    if (isClosed) return;
    _clearModels();
    if (failure.value == null) signInFailure.value = null;
  }

  AiConnection get _connection {
    final typedKey = key.value.trim();
    return AiConnection(
      service: serviceId.value,
      baseUrl: address.value.trim(),
      key: typedKey.isEmpty ? null : typedKey,
      headers: headersEdited.value
          ? {
              for (final header in headers)
                if (header.name.trim().isNotEmpty)
                  header.name.trim(): header.value.trim(),
            }
          : null,
    );
  }

  /// Runs one action with the page locked. Null when it failed; the reason is
  /// then in [failure].
  Future<T?> _run<T extends Object>(
    AiWork kind,
    Future<T> Function() action,
  ) async {
    work.value = kind;
    failure.value = null;
    if (kind != AiWork.switching) checks.value = null;
    try {
      return await action();
    } catch (error) {
      if (isClosed) return null;
      _log('AI ${kind.name} failed', error);
      failure.value = error;
      if (error is ApiException) _noteEnded(error.code);
      return null;
    } finally {
      if (!isClosed) work.value = null;
    }
  }

  /// A sign-in that ChatGPT no longer takes brings its button back.
  void _noteEnded(String? code) {
    if (code == 'ai_sign_in_needed') _ai.endChatGpt();
  }

  void _startForm({bool keepChecks = false}) {
    final current = settings!;
    // An account without a saved service is a set-up that was left halfway.
    final saved = current.service ?? (chatGptReady ? chatGptServiceId : null);
    final known = services.any((service) => service.id == saved);
    _fill(known ? saved! : services.first.id, keepChecks: keepChecks);
  }

  void _fill(String id, {bool keepChecks = false}) {
    final (startAddress, startModel) = _startOf(id);
    serviceId.value = id;
    address.value = startAddress;
    model.value = startModel;
    _clearSecrets();
    advancedOpen.value = false;
    _clearModels();
    failure.value = null;
    signInFailure.value = null;
    if (!keepChecks) checks.value = null;
  }

  /// The address and model the form starts with for a service: the saved ones,
  /// or the address the service is known to have.
  (String address, String model) _startOf(String id) {
    final current = settings;
    if (current?.service == id) {
      return (current?.baseUrl ?? '', current?.model ?? '');
    }
    return (services.firstWhere((service) => service.id == id).baseUrl, '');
  }

  /// A result belongs to what was tested, so an edit drops it.
  void _edited({bool connection = false}) {
    checks.value = null;
    failure.value = null;
    if (connection) _clearModels();
  }

  void _clearModels() {
    models.clear();
    noModels.value = false;
  }

  void _clearSecrets() {
    key.value = '';
    keyHidden.value = true;
    headers.clear();
    headersEdited.value = false;
  }

  /// Logs the kind of failure only: a request or an answer can hold the key.
  static void _log(String what, Object error) {
    final code = error is ApiException ? error.code : null;
    AppLogger.instance.log(
      '$what: ${code ?? error.runtimeType}',
      tag: 'ai-settings',
    );
  }

  @override
  void onClose() {
    _firstRead?.dispose();
    _chatGpt.cancel();
    _clearSecrets();
    super.onClose();
  }
}
