from fastapi import FastAPI, HTTPException
from pydantic import BaseModel
from typing import List, Optional
import uvicorn

app = FastAPI(title="SecureNet Vulnerability Engine")

class Device(BaseModel):
    ip_address: str
    device_name: Optional[str] = None
    open_ports: List[int] = []
    device_type: str = "Unknown"

class ScanResult(BaseModel):
    devices: List[Device]

class SecurityFinding(BaseModel):
    title: str
    description: str
    severity: str  # 'Critical', 'High', 'Medium', 'Low'
    advice: str

class AnalysisReport(BaseModel):
    overall_risk: str
    findings: List[SecurityFinding]
    device_count: int

# Mock Database for Vulnerabilities
VULNERABILITY_DB = {
    23: {
        "title": "Telnet Protocol Detected",
        "description": "Telnet transmits data in plain text, making it vulnerable to eavesdropping.",
        "severity": "Critical",
        "advice": "Disable Telnet and use SSH (Port 22) instead."
    },
    21: {
        "title": "FTP Protocol Detected",
        "description": "FTP is an insecure legacy protocol for file transfer.",
        "severity": "High",
        "advice": "Use SFTP or FTPS for secure file transfers."
    },
    3389: {
        "title": "RDP Exposed",
        "description": "Remote Desktop Protocol is often targeted by brute-force attacks.",
        "severity": "High",
        "advice": "Disable RDP if not needed, or use a VPN to access it."
    },
    80: {
        "title": "Insecure HTTP Admin Interface",
        "description": "The device web interface uses unencrypted HTTP.",
        "severity": "Medium",
        "advice": "Enable HTTPS on the device settings if available."
    },
    1900: {
        "title": "UPnP Service Exposed",
        "description": "Universal Plug and Play (UPnP) can allow attackers to bypass your firewall.",
        "severity": "Medium",
        "advice": "Disable UPnP in your router settings unless specifically needed."
    },
    445: {
        "title": "SMB Service Detected",
        "description": "Server Message Block (SMB) can be vulnerable to exploits like EternalBlue.",
        "severity": "High",
        "advice": "Ensure the device is fully patched and restrict SMB access to trusted users."
    },
    161: {
        "title": "SNMP Service Found",
        "description": "Simple Network Management Protocol can leak device information if not secured.",
        "severity": "Medium",
        "advice": "Disable SNMP or change the default community string from 'public'."
    }
}

@app.get("/")
async def root():
    return {"message": "SecureNet API is running"}

@app.post("/analyze", response_model=AnalysisReport)
async def analyze_network(scan: ScanResult):
    findings = []
    critical_count = 0
    high_count = 0

    for device in scan.devices:
        # Check ports
        for port in device.open_ports:
            if port in VULNERABILITY_DB:
                vuln = VULNERABILITY_DB[port]
                findings.append(SecurityFinding(
                    title=f"{vuln['title']} on {device.ip_address}",
                    description=vuln['description'],
                    severity=vuln['severity'],
                    advice=vuln['advice']
                ))
                if vuln['severity'] == "Critical":
                    critical_count += 1
                elif vuln['severity'] == "High":
                    high_count += 1

        # Heuristic: Check for common devices and suggest default credentials
        name_lower = (device.device_name or "").lower()
        type_lower = device.device_type.lower()
        if "router" in name_lower or "gateway" in name_lower or "router" in type_lower:
            findings.append(SecurityFinding(
                title=f"Potential Default Credentials on {device.ip_address}",
                description="Routers often ship with default passwords like 'admin' or 'password'.",
                severity="High",
                advice="Ensure you have changed the default administrator password for your router."
            ))
            high_count += 1
        elif "camera" in name_lower or "ipcam" in name_lower or "camera" in type_lower:
             findings.append(SecurityFinding(
                title=f"IoT Security Check on {device.ip_address}",
                description="IP Cameras are frequent targets for unauthorized access.",
                severity="Medium",
                advice="Verify that the camera firmware is up to date and that it uses a strong, unique password."
            ))

    # Determine overall risk
    if critical_count > 0:
        overall_risk = "High Risk"
    elif high_count > 0:
        overall_risk = "Medium Risk"
    else:
        overall_risk = "Low Risk"

    return AnalysisReport(
        overall_risk=overall_risk,
        findings=findings,
        device_count=len(scan.devices)
    )

if __name__ == "__main__":
    uvicorn.run(app, host="0.0.0.0", port=8000)
