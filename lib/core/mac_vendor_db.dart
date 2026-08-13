class MacVendorDb {
  static const Map<String, String> vendors = {
    "00:0C:29": "VMware",
    "00:50:56": "VMware",
    "00:05:5D": "D-Link",
    "00:AD:24": "Apple",
    "B8:27:EB": "Raspberry Pi",
    "DC:A6:32": "Raspberry Pi",
    "E4:5F:01": "Raspberry Pi",
    "00:1A:11": "Google",
    "3C:5A:B4": "Google (Pixel/Nest)",
    "00:25:9C": "Cisco",
    "A4:2B:B0": "Samsung",
    "00:21:2F": "Samsung",
    "BC:5F:F4": "ASRock",
    "70:4F:57": "TP-Link",
    "AC:84:C6": "TP-Link",
    "B0:4E:26": "TP-Link",
    "00:11:32": "Synology",
    "D8:07:B6": "Apple",
    "F0:18:98": "Apple",
    "00:17:88": "Philips Hue",
    "18:B4:30": "Nest",
    "44:D1:6E": "Ubiquiti",
    "78:8A:20": "Ubiquiti",
    "00:14:6C": "Netgear",
    "00:18:4D": "Netgear",
    "00:26:F2": "Netgear",
    "00:23:69": "Linksys",
    "00:0C:E5": "Linksys",
    "00:E0:4C": "Realtek",
    "00:16:3E": "Xen Project",
    "08:00:27": "Oracle (VirtualBox)",
    "54:60:09": "Google (Nest Mini)",
    "D4:F5:27": "Huawei",
    "C0:25:E9": "Microsoft",
    "F4:F2:6D": "Dell",
    "48:2A:E3": "HP",
    "00:1D:D9": "Microsoft (Xbox)",
  };

  static String getVendor(String? mac) {
    if (mac == null || mac.length < 8) return "Unknown Manufacturer";
    final cleanMac = mac.replaceAll('-', ':').toUpperCase();
    final oui = cleanMac.substring(0, 8);
    return vendors[oui] ?? "Unknown Manufacturer";
  }
}
