enum OdometerCheck { ok, tooLow, bigJump }

/// Plain Dart rules for odometer readings (no Flutter code, easy to unit test).
class OdometerValidator {
  static const int defaultMaxJump = 2000;

  static OdometerCheck check({
    required int newReading,
    required int current,
    int maxJump = defaultMaxJump,
  }) {
    if (newReading < current) return OdometerCheck.tooLow;
    if (newReading - current > maxJump) return OdometerCheck.bigJump;
    return OdometerCheck.ok;
  }
}
