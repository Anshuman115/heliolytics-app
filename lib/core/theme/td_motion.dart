import 'package:flutter/widgets.dart';

/// How long a motion takes: [duration], or no time at all when the phone asks
/// for reduced motion.
Duration tdMotion(BuildContext context, Duration duration) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
