import 'package:flutter/widgets.dart';

import 'package:heliolytics/core/widgets/components/td_large_text.dart';

/// Below this width, in dp, the side-by-side values of the You cards are cut.
const double _narrowWidth = 340;

/// Whether the You cards stack what they otherwise draw side by side: on a
/// narrow phone, or with enlarged text.
bool youCompact(BuildContext context) =>
    tdLargeText(context) || MediaQuery.sizeOf(context).width < _narrowWidth;
