# Implementation Plan: Scans Screen and Data Persistence Fix

The goal is to implement a new "Scans" screen that displays historical network scans. Each scan will include a user-defined name, timestamp, and location coordinates. We also need to fix the issue where scanned devices are not being correctly saved or linked to scans.

## User Review Required

> [!IMPORTANT]
> The data model changes (adding `scanName` to `ScanModel` and `scanId` to `DeviceModel`) will require a migration or clearing of old Hive data to ensure consistency.

## Proposed Changes

### [Models]

#### [MODIFY] [scan_model.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/models/scan_model.dart)
- Add `scanName` field (HiveField 5).
- Add `latitude` and `longitude` fields (HiveField 6, 7) for better coordinate storage.
- Update `fromJson` and `toJson`.

#### [MODIFY] [device_model.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/models/device_model.dart)
- Add `scanId` field (HiveField 8) to link devices to a specific scan.
- Update `fromJson`, `toJson`, and `copyWith`.

### [Services]

#### [MODIFY] [hive_service.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/services/hive_service.dart)
- Update `saveScan` to handle ID assignment and return the assigned ID.
- Update `saveDevices` to be more flexible if needed.

### [Screens]

#### [NEW] [scans_view.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/screens/scans_view.dart)
- Create a new screen that lists all scans from `scansStreamProvider`.
- Display scan name, time, total devices, and location coordinates.
- Allow tapping a scan to view devices found in that specific scan (optional but helpful).

#### [MODIFY] [scan_view.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/screens/scan_view.dart)
- Add a text input dialog at the end of the scan to prompt the user for a "Scan Name".
- Pass the generated `scanId` to the devices being saved.
- Ensure `Geolocator` data is split into lat/long.

#### [MODIFY] [home_screen.dart](file:///C:/Users/USER/StudioProjects/pcb_crack/lib/screens/home_screen.dart)
- Add "Scans" to the navigation drawer.
- Add `ScansView` to the `_views` list.

## Verification Plan

### Manual Verification
- Run a new scan.
- Verify the "Scan Name" dialog appears at the end.
- Enter a name and save.
- Navigate to the new "Scans" screen.
- Verify the scan appears with the correct name, time, and coordinates.
- Verify the device count matches what was found during the scan.
