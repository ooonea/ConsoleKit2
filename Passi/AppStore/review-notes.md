# Notes for App Review

- Stride does not require an account. No demo account is needed.
- Steps come from Apple Health when the reviewer allows Health access, and from the motion sensor otherwise. On a device without step data the count stays at zero until the reviewer walks with the device.
- HealthKit is used only to read step count, walking and running distance, and floors climbed. Stride never writes to Health.
- The app makes no network requests.
- To see the interface with sample data in a debug build, launch with the argument `-PassiDemo`. This option does not exist in App Store builds.
