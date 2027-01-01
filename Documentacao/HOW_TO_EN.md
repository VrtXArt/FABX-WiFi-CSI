# Setup and use

Environment: Ubuntu 24.04, Processing 4.3.4, Serial library, two ESP32 boards with compatible ESP-CSI csi_send and csi_recv firmware. FFmpeg and xwininfo are required for automatic X11 recording.

Power the transmitter and connect the receiver via USB. Check the serial port (default /dev/ttyACM0) and access permissions. Open FABX_CSI_DEMO_R03.pde in Processing and run it. Reset the receiver using EN if necessary. Wait for packets and remain still during warm-up and calibration. Observe the sphere and graph. Q or ESC closes the application and finalizes records on the Desktop.

For firmware reproduction, consult Espressif ESP-CSI csi_send and csi_recv examples. Use channel 11, HT40 and configure receiver UART for 921600 baud. The exact repository revision and full build configuration remain to be confirmed before identical reproduction can be promised. Working devices need not be reflashed.

## Building the included firmware

Install and activate ESP-IDF 5.5.0.
Projects are located in Firmware/csi_send and Firmware/csi_recv.

Enter each project directory separately and run:

    idf.py build

Dependencies are declared in manifests and dependencies.lock.

To flash a board, replace PORT with the correct serial port:

    idf.py -p PORT flash

Identify the transmitter and receiver before flashing.
Do not reflash devices that are already working.

Sources and configurations have been preserved, but builds
from this distribution copy have not yet been validated.
