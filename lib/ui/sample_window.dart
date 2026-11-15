/// Half-open interval: include the start, exclude the end.
bool inSampleWindow(DateTime sampledAt, DateTime start, DateTime end) =>
    !sampledAt.isBefore(start) && sampledAt.isBefore(end);
