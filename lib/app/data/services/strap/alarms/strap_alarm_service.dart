import 'package:get/get.dart';

import 'package:heliolytics/app/data/models/strap_alarm_slots.dart';
import 'package:heliolytics/app/data/services/api/api_service.dart';

/// The alarm slots on the strap.
///
/// No alarm protocol exists yet (ticket 142), so the slots come from the
/// `strap-alarms` capability fixture in debug builds and tests, and nowhere
/// else. A write keeps the value in memory for this session only.
class StrapAlarmService extends ApiService {
  StrapAlarmService(super.config, {super.dio, super.policy, super.signer});

  static const String capability = 'strap-alarms';

  final Rxn<StrapAlarmSlots> _slots = Rxn<StrapAlarmSlots>();

  /// The last value read or written; null before the first read.
  Rxn<StrapAlarmSlots> get slots => _slots;

  /// Reads the capability fixture; outside debug and tests it throws
  /// [CapabilityUnavailable].
  Future<StrapAlarmSlots> fetch() async {
    final data = await capabilityFixture(capability);
    final found = parseModel(capability, () => StrapAlarmSlots.fromJson(data));
    _slots.value = found;
    return found;
  }

  /// Turns one slot on or off by its id. An unknown id changes nothing.
  Future<StrapAlarmSlots> setSlotEnabled(String id, bool enabled) async {
    final current = _slots.value ?? await fetch();
    return _store(
      current.copyWith(
        slots: [
          for (final slot in current.slots)
            slot.id == id ? slot.copyWith(enabled: enabled) : slot,
        ],
      ),
    );
  }

  /// Adds a slot, or replaces the slot with the same id.
  Future<StrapAlarmSlots> saveSlot(StrapAlarmSlot slot) async {
    final current = _slots.value ?? await fetch();
    final exists = current.slots.any((each) => each.id == slot.id);
    return _store(
      current.copyWith(
        slots: [
          for (final each in current.slots) each.id == slot.id ? slot : each,
          if (!exists) slot,
        ],
      ),
    );
  }

  /// Removes one slot by its id.
  Future<StrapAlarmSlots> deleteSlot(String id) async {
    final current = _slots.value ?? await fetch();
    return _store(
      current.copyWith(
        slots: [
          for (final slot in current.slots)
            if (slot.id != id) slot,
        ],
      ),
    );
  }

  /// Removes every slot.
  Future<StrapAlarmSlots> deleteAll() async =>
      _store(const StrapAlarmSlots(slots: []));

  StrapAlarmSlots _store(StrapAlarmSlots value) {
    _slots.value = value;
    return value;
  }
}
