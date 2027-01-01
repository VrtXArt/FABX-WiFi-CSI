class FABXMotionDetector {

  static final String WARMUP = "warmup",
                      CALIBRATE = "calibrate",
                      DETECT = "detect";

  final double windowSec = 0.25;
  final double calibSec = 8;
  final double thresholdMultiplier = 1.5;
  final double hysteresisLow = 0.99;
  final double warmupMeasureSec = 3;

  String phase = WARMUP;

  double start = Double.NaN;
  double last = Double.NaN;
  double motionLevel = Double.NaN;
  double threshold = Double.NaN;
  double fps = Double.NaN;

  int n, count;
  boolean inMotion;

  double[] previous;

  ArrayList<Double> baseline = new ArrayList<>();

  DetectorState update(float[] a, double t) {

    if (a == null || a.length == 0 ||
        !Double.isFinite(t) ||
        (!Double.isNaN(last) && t < last))
      return snapshot();

    for (float x : a)
      if (!Float.isFinite(x) || x < 0)
        return snapshot();

    if (previous != null && a.length != n)
      return snapshot();

    if (previous == null) {

      n = a.length;
      previous = new double[n];

      for (int i = 0; i < n; i++)
        previous[i] = Math.log1p(a[i]);

      start = last = t;

      return snapshot();
    }

    double dt = t == last ? 0.001 : t - last;

    last = t;

    double sum = 0;

    for (int i = 0; i < n; i++) {

      double x = Math.log1p(a[i]);

      sum += Math.abs(x - previous[i]);

      previous[i] = x;
    }

    double raw = sum / n;

    double alpha = -Math.expm1(-dt / windowSec);

    motionLevel = Double.isNaN(motionLevel)
      ? raw
      : motionLevel + alpha * (raw - motionLevel);

    if (phase.equals(WARMUP)) {

      count++;

      if (t - start >= warmupMeasureSec) {

        fps = count / (t - start);

        phase = CALIBRATE;

        start = t;
      }

      return snapshot();
    }

    if (phase.equals(CALIBRATE)) {

      baseline.add(motionLevel);

      if (t - start >= calibSec &&
          baseline.size() >= 20) {

        double m = median(baseline);

        ArrayList<Double> d = new ArrayList<>();

        for (double v : baseline)
          d.add(Math.abs(v - m));

        threshold = m + thresholdMultiplier *
          Math.max(1e-5, 1.4826 * median(d));

        phase = DETECT;
      }

      return snapshot();
    }

    if (inMotion) {

      if (motionLevel < threshold * hysteresisLow)
        inMotion = false;

    } else {

      if (motionLevel > threshold)
        inMotion = true;
    }

    return snapshot();
  }

  double median(ArrayList<Double> a) {

    double[] v = a.stream()
      .mapToDouble(Double::doubleValue)
      .sorted()
      .toArray();

    return (v[(v.length - 1) / 2] +
            v[v.length / 2]) / 2;
  }

  void recalibrate() {

    phase = WARMUP;

    previous = null;

    baseline.clear();

    start = last = motionLevel =
      threshold = fps = Double.NaN;

    count = n = 0;

    inMotion = false;
  }

  DetectorState snapshot() {

    return new DetectorState(
      phase,
      inMotion,
      motionLevel,
      threshold,
      fps,
      n,
      phase.equals(DETECT) ? 1 :
      phase.equals(CALIBRATE) ?
      Math.min(1, (last - start) / calibSec) : 0
    );
  }

  class DetectorState {

    final String phase;

    final boolean inMotion;

    final double motionLevel;
    final double threshold;
    final double fps;
    final double calibrationProgress;

    final int targetLength;

    DetectorState(
      String p,
      boolean b,
      double m,
      double th,
      double f,
      int n,
      double c
    ) {

      phase = p;
      inMotion = b;
      motionLevel = m;
      threshold = th;
      fps = f;
      targetLength = n;
      calibrationProgress = c;
    }
  }
}
