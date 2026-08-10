# Wi-Fi Security Auditor Implementation Plan

Build a Flutter application that scans the local network for devices, manages them via Supabase, and alerts on unknown entries.

## User Review Required

> [!IMPORTANT]
> **Supabase Configuration**: You will need to provide your Supabase URL and Anon Key. I will create a `lib/core/constants.dart` file where you can fill these in.
> **Network Permissions**: Scanning local networks requires specific permissions on Android (ACCESS_FINE_LOCATION) and iOS (Local Network Usage).

## Proposed Changes

### Configuration

#### [MODIFY] [pubspec.yaml](file:///C:/Users/USER/StudioProjects/pcb_crack/pubspec.yaml)
Add dependencies: `network_info_plus`, `dart_ping`, `supabase_flutter`, `provider`.

#### [NEW] [constants.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/core/constants.dart)
Store Supabase credentials and app-wide constants.

---

### Data Models

#### [NEW] [device_model.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/models/device_model.dart)
Represents a network device (IP, Name, Trusted status, etc.).

#### [NEW] [scan_model.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/models/scan_model.dart)
Represents a scan history record.

---

### Logic & Services

#### [NEW] [network_service.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/services/network_service.dart)
Handles IP discovery using parallel ping requests.

#### [NEW] [supabase_service.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/services/supabase_service.dart)
Handles Auth, DB persistence, and Realtime listeners.

---

### Presentation Layer (UI)

#### [MODIFY] [main.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/main.dart)
App entry point, initialization, and Provider setup.

#### [NEW] [home_screen.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/screens/home_screen.dart)
Main dashboard with scan action and device list.

#### [NEW] [login_screen.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/screens/login_screen.dart)
Supabase authentication UI.

---

## Verification Plan

### Automated Tests
- Unit tests for `NetworkService` to verify subnet calculation.
- Unit tests for `DeviceModel` JSON serialization.

### Manual Verification
1. Run the app on an Android emulator or physical device.
2. Sign up/Log in using Supabase.
3. Perform a network scan.
4. Verify devices are listed and stored in the Supabase dashboard.
5. Mark a device as "Trusted" and verify the update.
