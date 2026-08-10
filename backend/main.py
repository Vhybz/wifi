from fastapi import FastAPI, HTTPException, Depends
from pydantic import BaseModel
from typing import List, Optional
import uvicorn
import os
from sqlalchemy import create_url, create_engine, Column, Integer, String, Text, ForeignKey, Float
from sqlalchemy.ext.declarative import declarative_base
from sqlalchemy.orm import sessionmaker, Session
from dotenv import load_dotenv

load_dotenv()

# Database Setup
DATABASE_URL = os.getenv("DATABASE_URL")
if not DATABASE_URL:
    # Fallback to SQLite for local development if POSTGRES is not provided
    DATABASE_URL = "sqlite:///./wifi_auditor.db"

engine = create_engine(DATABASE_URL)
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
Base = declarative_base()

# Database Models
class Vulnerability(Base):
    __tablename__ = "vulnerabilities"
    port = Column(Integer, primary_key=True, index=True)
    title = Column(String(255), nullable=False)
    description = Column(Text, nullable=False)
    severity = Column(String(50), nullable=False)
    advice = Column(Text, nullable=False)

Base.metadata.create_all(bind=engine)

app = FastAPI(title="SecureNet Vulnerability Engine")

# Dependency
def get_db():
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()

# Pydantic Models for API
class Device(BaseModel):
    ip_address: str
    mac_address: Optional[str] = None
    device_name: Optional[str] = None
    open_ports: List[int] = []
    device_type: str = "Unknown"

# Common MAC OUI Database
VENDOR_DB = {
    "00:0C:29": "VMware",
    "00:50:56": "VMware",
    "00:05:5D": "D-Link",
    "00:AD:24": "Apple",
    "B8:27:EB": "Raspberry Pi Foundation",
    "DC:A6:32": "Raspberry Pi Foundation",
    "E4:5F:01": "Raspberry Pi Foundation",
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
    "18:B4:30": "Nest Labs",
    "44:D1:6E": "Ubiquiti",
    "78:8A:20": "Ubiquiti",
    "00:14:6C": "Netgear",
    "00:18:4D": "Netgear",
    "00:26:F2": "Netgear",
    "00:23:69": "Linksys",
    "00:25:9C": "Linksys",
    "00:0C:E5": "Linksys",
}

def get_vendor(mac: Optional[str]) -> str:
    if not mac or len(mac) < 8:
        return "Unknown Manufacturer"

    # Standardize format to XX:XX:XX
    clean_mac = mac.replace("-", ":").upper()
    oui = clean_mac[:8]
    return VENDOR_DB.get(oui, "Unknown Manufacturer")

class ScanResult(BaseModel):
    devices: List[Device]

class SecurityFinding(BaseModel):
    title: str
    description: str
    severity: str  # 'Critical', 'High', 'Medium', 'Low'
    advice: str
    vendor: Optional[str] = None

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

@app.on_event("startup")
def startup_populate_db():
    db = SessionLocal()
    # Pre-populate common vulnerabilities if empty
    if db.query(Vulnerability).count() == 0:
        common_vulns = [
            Vulnerability(port=23, title="Telnet Protocol Detected", description="Telnet transmits data in plain text, making it vulnerable to eavesdropping.", severity="Critical", advice="Disable Telnet and use SSH (Port 22) instead."),
            Vulnerability(port=21, title="FTP Protocol Detected", description="FTP is an insecure legacy protocol for file transfer.", severity="High", advice="Use SFTP or FTPS for secure file transfers."),
            Vulnerability(port=3389, title="RDP Exposed", description="Remote Desktop Protocol is often targeted by brute-force attacks.", severity="High", advice="Disable RDP if not needed, or use a VPN to access it."),
            Vulnerability(port=80, title="Insecure HTTP Admin Interface", description="The device web interface uses unencrypted HTTP.", severity="Medium", advice="Enable HTTPS on the device settings if available."),
            Vulnerability(port=1900, title="UPnP Service Exposed", description="Universal Plug and Play (UPnP) can allow attackers to bypass your firewall.", severity="Medium", advice="Disable UPnP in your router settings unless specifically needed."),
            Vulnerability(port=445, title="SMB Service Detected", description="Server Message Block (SMB) can be vulnerable to exploits like EternalBlue.", severity="High", advice="Ensure the device is fully patched and restrict SMB access to trusted users."),
            Vulnerability(port=161, title="SNMP Service Found", description="Simple Network Management Protocol can leak device information if not secured.", severity="Medium", advice="Disable SNMP or change the default community string from 'public'."),
        ]
        db.add_all(common_vulns)
        db.commit()
    db.close()

@app.get("/")
async def root():
    return {"message": "SecureNet API is running"}

@app.post("/analyze", response_model=AnalysisReport)
async def analyze_network(scan: ScanResult, db: Session = Depends(get_db)):
    findings = []
    critical_count = 0
    high_count = 0

    for device in scan.devices:
        vendor = get_vendor(device.mac_address)

        # Check ports against Database
        for port in device.open_ports:
            vuln = db.query(Vulnerability).filter(Vulnerability.port == port).first()
            if vuln:
                findings.append(SecurityFinding(
                    title=f"{vuln.title} on {device.ip_address}",
                    description=vuln.description,
                    severity=vuln.severity,
                    advice=vuln.advice,
                    vendor=vendor
                ))
                if vuln.severity == "Critical":
                    critical_count += 1
                elif vuln.severity == "High":
                    high_count += 1

        # Heuristic: Check for common devices and suggest default credentials
        name_lower = (device.device_name or "").lower()
        type_lower = device.device_type.lower()
        vendor_lower = vendor.lower()

        if "router" in name_lower or "gateway" in name_lower or "router" in type_lower or "tp-link" in vendor_lower:
            findings.append(SecurityFinding(
                title=f"Potential Default Credentials on {device.ip_address}",
                description=f"Devices from {vendor} often ship with default passwords like 'admin' or 'password'.",
                severity="High",
                advice="Ensure you have changed the default administrator password for your router.",
                vendor=vendor
            ))
            high_count += 1
        elif "camera" in name_lower or "ipcam" in name_lower or "camera" in type_lower or "vmware" in vendor_lower:
             findings.append(SecurityFinding(
                title=f"IoT/Virtual Security Check on {device.ip_address}",
                description=f"Detected {vendor} hardware which may have specialized security requirements.",
                severity="Medium",
                advice="Verify that the device firmware is up to date and that it uses a strong, unique password.",
                vendor=vendor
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
