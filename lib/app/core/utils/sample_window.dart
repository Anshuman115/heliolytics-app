bool inSampleWindow(DateTime sampledAt, DateTime start, DateTime end) =>
    !sampledAt.isBefore(start) && sampledAt.isBefore(end);
