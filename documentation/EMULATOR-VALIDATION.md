# Emulator validation

The repository provides deterministic source, algorithm and media verification. Interactive validation remains a separate human-observed activity.

For cassette testing, use a 48K Spectrum configuration and load `original/TextMachine.tzx`. For disk testing, enable Didaktik 80/MDOS and mount both original D80 images. Verify installation, editor startup, input, 32/64-column display switching, file operations, Font Editor loading and at least one printer path supported by the chosen emulator or hardware.

A successful deterministic build is not a substitute for observing keyboard timing, ROM hand-off and external-device behaviour in a full emulator.
