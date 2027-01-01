# Technical operation — R03

ESP32 TX → ESP-NOW → ESP32 RX/CSI → serial → Processing → detector → temporal filter → sphere and graph.

Local ESP-CSI sources specify channel 11, HT40 and a nominal transmission rate of 100 packets/s. Receiver serial rate: 921600 baud. Exact correspondence between flashed binaries and source files has not been verified.

The parser accepts 384 integer Q,I values and discards the first two pairs, retaining 190 amplitudes A = sqrt(I²+Q²). Raw activity is the mean absolute difference between log(1+A) values of consecutive packets. Exponential smoothing uses alpha = 1-exp(-dt/0.25). Timing is based on host arrival, not radio timestamps.

Warm-up: 3 s; calibration: 8 s with at least 20 samples; threshold = median + 1.5 × max(0.00001, 1.4826 × MAD). Hysteresis: 0.99. Visual persistence: activation 0.05 s, rest 0.40 s. Sphere oscillation: 0.65 Hz; visual smoothing: 0.16. Sphere position does not indicate physical position.

Test on January 1, 2027: 2238 accepted CSI packets, zero recorded invalid packets; 75.5 s video. No independent physical movement annotations are available to calculate accuracy. Sensitivity depends on geometry, reflections and interference. CSV contains aggregate metrics, not raw I/Q pairs. Historical filenames say R02 although they belong to the final R03 session.

ESP-CSI commit: `8633d67152db2808f141cc1595970aa9cf406045`
