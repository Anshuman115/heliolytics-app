/// ZeppOS encrypted HEALTH configuration endpoint and wire identifiers.
const int strapHealthConfigEndpoint = 0x000a;
const int strapHealthConfigRequest = 0x03;
const int strapHealthConfigResponse = 0x04;
const int strapHealthConfigSet = 0x05;
const int strapHealthConfigAck = 0x06;
const int strapHealthGroup = 0x08;
const int strapHealthTypeBool = 0x0b;
const int strapHealthTypeByte = 0x10;
const int strapHealthKeySleepBreathing = 0x12;
const int strapHealthKeyAllDay = 0x31;
const int strapHealthKeyLowAlert = 0x32;

/// SpO2 percentages the strap accepts for its low-alert threshold; 0 is off.
const List<int> strapHealthLowAlertChoices = [0, 80, 85, 90];

/// The one place the low-alert choice rule is enforced; throws for other values.
int requireStrapHealthLowAlertChoice(int value) {
  if (!strapHealthLowAlertChoices.contains(value)) {
    throw ArgumentError.value(value, 'value', 'must be 0, 80, 85 or 90');
  }
  return value;
}
