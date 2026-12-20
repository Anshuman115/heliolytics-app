/// Authorization info decoded from unencrypted `10 00 01` on endpoint 0x0082.
class StrapAuthInfo {
  const StrapAuthInfo({
    required this.version,
    required this.apiLevel,
    required this.allowLocalBinding,
    required this.supportsPrepareBind,
    required this.boundAppIds,
    required this.supportsDeviceReady,
    this.newBindingProcedure,
    this.unbindToSystemCleaningPage,
  });

  final int version;
  final int apiLevel;
  final int allowLocalBinding;
  final bool supportsPrepareBind;
  final List<int> boundAppIds;
  final bool supportsDeviceReady;
  final bool? newBindingProcedure;
  final bool? unbindToSystemCleaningPage;
}
