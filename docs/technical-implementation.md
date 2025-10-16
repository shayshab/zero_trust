# Zero Trust: Technical Implementation Guide

## Table of Contents
1. [Architecture Overview](#architecture-overview)
2. [Implementation Phases](#implementation-phases)
3. [Identity and Access Management](#identity-and-access-management)
4. [Network Segmentation](#network-segmentation)
5. [Device Management](#device-management)
6. [Data Protection](#data-protection)
7. [Monitoring and Analytics](#monitoring-and-analytics)
8. [API and Application Security](#api-and-application-security)

---

## Architecture Overview

### Zero Trust Architecture Components

```
┌─────────────────────────────────────────────────────────────┐
│                    Policy Engine (PE)                        │
│  - Access decision logic                                      │
│  - Risk scoring                                              │
│  - Policy evaluation                                          │
└─────────────────────────────────────────────────────────────┘
                            ↑ ↓
┌─────────────────────────────────────────────────────────────┐
│              Policy Administrator (PA)                       │
│  - Session management                                        │
│  - Token generation                                          │
│  - Trust establishment                                       │
└─────────────────────────────────────────────────────────────┘
                            ↑ ↓
┌─────────────────────────────────────────────────────────────┐
│          Policy Enforcement Point (PEP)                      │
│  - Access gateway                                            │
│  - Traffic inspection                                        │
│  - Policy enforcement                                        │
└─────────────────────────────────────────────────────────────┘
                            ↑ ↓
┌─────────────────────────────────────────────────────────────┐
│              Continuous Diagnostics & Monitoring             │
│  - SIEM integration                                          │
│  - UEBA                                                      │
│  - Threat intelligence                                       │
└─────────────────────────────────────────────────────────────┘
```

### Technology Stack

**Identity & Access:**
- Identity Provider: Azure AD, Okta, Auth0
- MFA: Microsoft Authenticator, Duo, YubiKey
- SSO: SAML 2.0, OAuth 2.0, OpenID Connect

**Network:**
- SD-WAN: VMware SD-WAN, Cisco SD-WAN
- Micro-segmentation: Illumio, Guardicore, NSX
- ZTNA: Zscaler ZPA, Cloudflare Access, Perimeter 81

**Device Management:**
- EMM/MDM: Microsoft Intune, VMware Workspace ONE
- EDR: CrowdStrike, SentinelOne, Microsoft Defender
- DLP: Microsoft Purview, Symantec DLP

**Monitoring:**
- SIEM: Splunk, Azure Sentinel, IBM QRadar
- UEBA: Exabeam, Securonix
- SOAR: Splunk Phantom, Microsoft Sentinel

---

## Implementation Phases

### Phase 1: Assessment and Planning (Weeks 1-4)

#### 1.1 Current State Assessment

**Network Discovery:**
```bash
# Network scanning and inventory
nmap -sn 192.168.1.0/24 > network_inventory.txt
# Device fingerprinting
nmap -sV -O target_ip > device_fingerprint.txt
```

**Application Inventory:**
- Document all applications and services
- Map data flows and dependencies
- Identify critical assets
- Classify data sensitivity

**User and Device Inventory:**
- Active Directory/LDAP audit
- Device registry review
- Access rights analysis
- Privileged account identification

#### 1.2 Risk Assessment

**Threat Modeling:**
1. Identify assets and data
2. Identify threats and vulnerabilities
3. Assess impact and likelihood
4. Prioritize risks
5. Define mitigation strategies

**Risk Scoring Matrix:**
```
High Risk:    Critical data + External access + High privileges
Medium Risk:  Internal data + Internal access + Standard privileges
Low Risk:     Public data + Read-only access + Limited privileges
```

#### 1.3 Architecture Design

**Reference Architecture:**
```
Internet
    ↓
Cloud Access Security Broker (CASB)
    ↓
Identity Provider (IdP)
    ↓
Zero Trust Network Access (ZTNA)
    ↓
Micro-segmented Network
    ↓
Protected Resources
```

---

## Identity and Access Management

### 2.1 Identity Provider Setup

#### Azure AD Configuration

**Step 1: Configure Identity Providers**
```powershell
# Connect to Azure AD
Connect-AzureAD

# Create custom security attributes
$attributes = @{
    DisplayName = "Security Clearance"
    Description = "Employee security clearance level"
    AttributeSet = "Security"
    IsCollection = $false
}
New-AzureADMSAttributeSet @attributes
```

**Step 2: Enable MFA**
```powershell
# Enable MFA for all users
$mfa = New-Object -TypeName Microsoft.Online.Administration.StrongAuthenticationRequirement
$mfa.RelyingParty = "*"
$mfa.State = "Enabled"
$mfaSettings = @($mfa)

Set-MsolUser -UserPrincipalName user@domain.com -StrongAuthenticationRequirements $mfaSettings
```

#### Okta Configuration

**Step 1: Application Integration**
```json
{
  "name": "Zero Trust Web App",
  "label": "Secure Application",
  "signOnMode": "SAML_2_0",
  "credentials": {
    "userNameTemplate": {
      "template": "${source.login}",
      "type": "BUILT_IN"
    }
  },
  "settings": {
    "signOn": {
      "defaultRelayState": "",
      "ssoAcsUrl": "https://app.example.com/saml/acs",
      "audienceOverride": "https://app.example.com",
      "recipient": "https://app.example.com/saml/acs",
      "destination": "https://app.example.com/saml/acs",
      "authnContextClassRef": "urn:oasis:names:tc:SAML:2.0:ac:classes:PasswordProtectedTransport",
      "responseSigned": true,
      "assertionSigned": true,
      "signatureAlgorithm": "RSA_SHA256",
      "digestAlgorithm": "SHA256"
    }
  }
}
```

### 2.2 Conditional Access Policies

#### Microsoft Azure AD Conditional Access

**Policy 1: Require MFA for All Users**
```json
{
  "displayName": "Require MFA for All Users",
  "state": "enabled",
  "conditions": {
    "applications": {
      "includeApplications": ["All"]
    },
    "users": {
      "includeUsers": ["All"]
    }
  },
  "grantControls": {
    "operator": "AND",
    "builtInControls": ["mfa"]
  }
}
```

**Policy 2: Block Legacy Authentication**
```json
{
  "displayName": "Block Legacy Authentication",
  "state": "enabled",
  "conditions": {
    "clientAppTypes": ["exchangeActiveSync", "other"]
  },
  "grantControls": {
    "operator": "AND",
    "builtInControls": ["block"]
  }
}
```

**Policy 3: Require Compliant Device**
```json
{
  "displayName": "Require Compliant Device",
  "state": "enabled",
  "conditions": {
    "applications": {
      "includeApplications": ["All"]
    }
  },
  "grantControls": {
    "operator": "AND",
    "builtInControls": ["compliantDevice"]
  }
}
```

**Policy 4: Location-Based Access**
```json
{
  "displayName": "Require Trusted Location",
  "state": "enabled",
  "conditions": {
    "locations": {
      "includeLocations": ["All"],
      "excludeLocations": ["TrustedIPs"]
    }
  },
  "grantControls": {
    "operator": "AND",
    "builtInControls": ["mfa"]
  }
}
```

### 2.3 Privileged Access Management (PAM)

#### Just-In-Time Access

**PowerShell Script for JIT Access:**
```powershell
# JIT Access Script
function Grant-JITAccess {
    param(
        [string]$UserPrincipalName,
        [string]$Resource,
        [int]$DurationMinutes = 60,
        [string]$Justification
    )
    
    # Log the request
    Write-Log -Message "JIT Access Request: $UserPrincipalName to $Resource"
    
    # Verify user identity
    $user = Get-AzureADUser -ObjectId $UserPrincipalName
    
    # Check if user has required MFA
    $mfaStatus = Get-MsolUser -UserPrincipalName $UserPrincipalName | 
                 Select-Object -ExpandProperty StrongAuthenticationRequirements
    
    if (-not $mfaStatus) {
        throw "User must have MFA enabled"
    }
    
    # Grant temporary access
    $endTime = (Get-Date).AddMinutes($DurationMinutes)
    
    # Add user to privileged role
    Add-AzureADDirectoryRoleMember -ObjectId $roleId -RefObjectId $user.ObjectId
    
    # Schedule removal
    $job = Start-Job -ScriptBlock {
        param($userId, $roleId)
        Start-Sleep -Seconds ($DurationMinutes * 60)
        Remove-AzureADDirectoryRoleMember -ObjectId $roleId -MemberId $userId
    } -ArgumentList $user.ObjectId, $roleId
    
    Write-Output "JIT Access granted until $endTime"
}

# Usage
Grant-JITAccess -UserPrincipalName "admin@company.com" `
                -Resource "Production Database" `
                -DurationMinutes 120 `
                -Justification "Emergency maintenance"
```

---

## Network Segmentation

### 3.1 Micro-segmentation Implementation

#### Illumio Configuration

**Segment Definition:**
```yaml
# illumio_segment.yaml
apiVersion: v1
kind: Segment
metadata:
  name: production-web-tier
  labels:
    environment: production
    tier: web
spec:
  enforcement: enabled
  ingress:
    - from:
        - segment: production-db-tier
      ports:
        - protocol: TCP
          port: 3306
      allowed: true
  egress:
    - to:
        - segment: production-db-tier
      ports:
        - protocol: TCP
          port: 3306
      allowed: true
    - to:
        - segment: production-cache-tier
      ports:
        - protocol: TCP
          port: 6379
      allowed: true
```

#### NSX-T Micro-segmentation

**Security Policy:**
```json
{
  "display_name": "Web-to-DB Security Policy",
  "category": "Application",
  "rules": [
    {
      "display_name": "Allow Web to DB",
      "source_groups": ["WEB_TIER"],
      "destination_groups": ["DB_TIER"],
      "services": ["MYSQL"],
      "action": "ALLOW",
      "logged": true,
      "profiles": ["ANY"]
    },
    {
      "display_name": "Block All Other",
      "source_groups": ["WEB_TIER"],
      "destination_groups": ["DB_TIER"],
      "action": "DROP",
      "logged": true
    }
  ]
}
```

### 3.2 Software-Defined Perimeter

#### Zscaler ZPA Configuration

**Application Segment:**
```json
{
  "name": "Production Database",
  "domain": "prod-db.internal",
  "segment_group_id": "sg-123456",
  "tcp_port_ranges": ["3306"],
  "udp_port_ranges": [],
  "server_groups": [
    {
      "name": "MySQL Servers",
      "servers": [
        {
          "address": "10.0.1.10",
          "port": 3306
        }
      ]
    }
  ],
  "clientless_apps": [],
  "common_apps_dto": [],
  "policy_migrated": true
}

**Access Policy:**
```json
{
  "name": "DB Access Policy",
  "action": "ALLOW",
  "rule_order": 1,
  "conditions": [
    {
      "operands": [
        {
          "object_type": "USER",
          "lhs": "department",
          "rhs": "Engineering"
        }
      ],
      "operator": "AND"
    },
    {
      "operands": [
        {
          "object_type": "DEVICE",
          "lhs": "device_type",
          "rhs": "Managed"
        }
      ],
      "operator": "AND"
    }
  ]
}
```

---

## Device Management

### 4.1 Microsoft Intune Configuration

#### Device Compliance Policy

**PowerShell Script:**
```powershell
# Create compliance policy
$policy = New-DeviceCompliancePolicy -Name "Zero Trust Compliance Policy" `
    -Platform "Windows10AndLater" `
    -RequirePassword true `
    -PasswordRequired true `
    -PasswordMinimumLength 12 `
    -PasswordRequiredType "alphanumeric" `
    -RequireBitLocker true `
    -RequireSecureBoot true `
    -RequireTPM true `
    -RequireAntivirus true `
    -RequireDefender true `
    -RequireFirewall true `
    -RequireWindowsDefenderAntimalware true `
    -RequireWindowsDefenderAntivirus true `
    -RequireWindowsDefenderApplicationGuard true `
    -RequireWindowsDefenderExploitGuard true

# Assign policy to group
Add-DeviceCompliancePolicyAssignment -Id $policy.Id -TargetGroupId $groupId
```

#### Device Configuration Profile

**JSON Configuration:**
```json
{
  "displayName": "Zero Trust Device Config",
  "description": "Zero Trust security configuration",
  "platformType": "windows10",
  "settings": {
    "deviceLock": {
      "requirePin": true,
      "requireFingerprint": false,
      "requireFace": true
    },
    "windowsDefender": {
      "realTimeProtection": true,
      "cloudProtection": true,
      "networkInspectionSystem": true
    },
    "bitlocker": {
      "encryptionMethod": "XTS_AES_256",
      "requireStorageCardEncryption": true,
      "requireDeviceEncryption": true
    },
    "firewall": {
      "firewallEnabled": true,
      "firewallBlockInboundConnections": true
    }
  }
}
```

### 4.2 Endpoint Detection and Response (EDR)

#### CrowdStrike Configuration

**Sensor Installation:**
```bash
#!/bin/bash
# CrowdStrike sensor installation script

# Download sensor
wget https://falcon.crowdstrike.com/sensors/download/<CID>/<FILENAME>

# Install sensor
sudo dpkg -i falcon-sensor_*.deb

# Configure sensor
sudo /opt/CrowdStrike/falconctl -s --cid=<CID>
sudo /opt/CrowdStrike/falconctl -s --provisioning-token=<TOKEN>

# Start service
sudo systemctl enable falcon-sensor
sudo systemctl start falcon-sensor

# Verify installation
sudo /opt/CrowdStrike/falconctl -g --cid
```

**Detection Rules:**
```yaml
# detection_rule.yaml
name: Suspicious PowerShell Activity
description: Detect suspicious PowerShell execution patterns
enabled: true
pattern:
  - event_type: "ProcessRollup2"
    command_line: 
      - contains: "powershell"
      - contains: "-encodedcommand"
      - contains: "downloadstring"
  - event_type: "NetworkConnectIP4"
    remote_ip: 
      - not_in: ["trusted_ip_ranges"]
action:
  - block_process
  - quarantine_device
  - alert_security_team
  - log_event
```

---

## Data Protection

### 5.1 Data Classification

#### Classification Script

```python
#!/usr/bin/env python3
"""
Data Classification Script
Automatically classifies data based on content analysis
"""

import re
import os
from enum import Enum

class DataClassification(Enum):
    PUBLIC = "Public"
    INTERNAL = "Internal"
    CONFIDENTIAL = "Confidential"
    RESTRICTED = "Restricted"

class DataClassifier:
    def __init__(self):
        # Define patterns for sensitive data
        self.patterns = {
            'ssn': r'\b\d{3}-\d{2}-\d{4}\b',
            'credit_card': r'\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b',
            'email': r'\b[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Z|a-z]{2,}\b',
            'phone': r'\b\d{3}[-.]?\d{3}[-.]?\d{4}\b',
            'ip_address': r'\b\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\b',
            'api_key': r'[Aa][Pp][Ii][_\-]?[Kk][Ee][Yy][\s=:]+[A-Za-z0-9]{20,}',
        }
        
    def classify_file(self, file_path):
        """Classify a file based on its content"""
        try:
            with open(file_path, 'r', encoding='utf-8', errors='ignore') as f:
                content = f.read()
                
            # Check for sensitive patterns
            sensitive_count = 0
            for pattern_name, pattern in self.patterns.items():
                matches = re.findall(pattern, content)
                if matches:
                    sensitive_count += len(matches)
                    print(f"Found {len(matches)} {pattern_name} patterns")
            
            # Determine classification
            if sensitive_count >= 10:
                return DataClassification.RESTRICTED
            elif sensitive_count >= 5:
                return DataClassification.CONFIDENTIAL
            elif sensitive_count >= 1:
                return DataClassification.INTERNAL
            else:
                return DataClassification.PUBLIC
                
        except Exception as e:
            print(f"Error classifying file {file_path}: {e}")
            return DataClassification.INTERNAL
    
    def apply_classification_label(self, file_path, classification):
        """Apply classification label to file metadata"""
        # This would integrate with DLP or file system
        print(f"Classifying {file_path} as {classification.value}")
        
        # Example: Add NTFS classification tag
        if os.name == 'nt':
            os.system(f'icacls "{file_path}" /setintegritylevel {classification.value}')

if __name__ == "__main__":
    classifier = DataClassifier()
    
    # Example usage
    test_files = [
        "public_document.txt",
        "customer_data.csv",
        "financial_report.xlsx"
    ]
    
    for file_path in test_files:
        classification = classifier.classify_file(file_path)
        classifier.apply_classification_label(file_path, classification)
```

### 5.2 Data Loss Prevention (DLP)

#### Microsoft Purview DLP Policy

**JSON Policy:**
```json
{
  "name": "Zero Trust DLP Policy",
  "description": "Prevent data exfiltration",
  "priority": 1,
  "state": "enabled",
  "rules": [
    {
      "name": "Block SSN Export",
      "description": "Block export of SSNs",
      "state": "enabled",
      "conditions": {
        "sensitive_info_types": [
          {
            "id": "U.S. Social Security Number (SSN)",
            "min_count": 1,
            "confidence": 85
          }
        ]
      },
      "actions": [
        {
          "type": "block",
          "scope": "all"
        },
        {
          "type": "notify",
          "recipients": ["security@company.com"]
        }
      ]
    },
    {
      "name": "Audit Credit Card Numbers",
      "description": "Audit credit card number access",
      "state": "enabled",
      "conditions": {
        "sensitive_info_types": [
          {
            "id": "Credit Card Number",
            "min_count": 1,
            "confidence": 75
          }
        ]
      },
      "actions": [
        {
          "type": "audit",
          "scope": "all"
        }
      ]
    }
  ]
}
```

---

## Monitoring and Analytics

### 6.1 SIEM Configuration

#### Splunk Zero Trust Dashboard

**Search Query:**
```spl
index=security 
| eval risk_score=0
| eval risk_score=risk_score+if(match(action, "deny"), 10, 0)
| eval risk_score=risk_score+if(match(user, "admin"), 5, 0)
| eval risk_score=risk_score+if(match(device_type, "unmanaged"), 15, 0)
| eval risk_score=risk_score+if(match(location, "unknown"), 10, 0)
| eval risk_score=risk_score+if(rate(user, 1h) > 100, 20, 0)
| where risk_score > 25
| stats count by user, device, location, action, risk_score
| sort -risk_score
```

### 6.2 User and Entity Behavior Analytics (UEBA)

#### Exabeam Configuration

**Behavioral Baseline:**
```yaml
# ueba_baseline.yaml
entity_type: user
baseline_period: 30d
metrics:
  - login_frequency
  - data_access_volume
  - application_usage
  - network_activity
  - device_usage

anomaly_detection:
  threshold: 3.0  # 3 standard deviations
  sensitivity: high
  
alerts:
  - type: impossible_travel
    enabled: true
    max_speed: 500  # mph
    
  - type: unusual_data_access
    enabled: true
    volume_increase: 200  # percent
    
  - type: after_hours_activity
    enabled: true
    hours: [22, 23, 0, 1, 2, 3, 4, 5]
```

---

## API and Application Security

### 7.1 API Gateway Configuration

#### Kong API Gateway

**Zero Trust Plugin:**
```yaml
# kong_config.yaml
_format_version: "3.0"

services:
  - name: backend-api
    url: https://backend.internal:8080
    plugins:
      - name: oauth2
        config:
          scopes:
            - read
            - write
          mandatory_scope: true
          token_expiration: 3600
      
      - name: rate-limiting
        config:
          minute: 100
          hour: 1000
          policy: local
      
      - name: cors
        config:
          origins:
            - https://app.example.com
          methods:
            - GET
            - POST
            - PUT
            - DELETE
          credentials: true
      
      - name: request-validator
        config:
          body_schema: |
            {
              "type": "object",
              "required": ["user_id", "action"],
              "properties": {
                "user_id": {"type": "string"},
                "action": {"type": "string"}
              }
            }
```

### 7.2 Service Mesh (Istio)

**mTLS Configuration:**
```yaml
# istio_mtls.yaml
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
  namespace: production
spec:
  mtls:
    mode: STRICT

---
apiVersion: security.istio.io/v1beta1
kind: AuthorizationPolicy
metadata:
  name: api-access-policy
  namespace: production
spec:
  selector:
    matchLabels:
      app: api-server
  action: ALLOW
  rules:
    - from:
        - source:
            principals: ["cluster.local/ns/default/sa/api-client"]
      to:
        - operation:
            methods: ["GET", "POST"]
      when:
        - key: request.auth.claims[groups]
          values: ["developers"]
```

---

## Implementation Checklist

### Phase 1: Foundation (Weeks 1-4)
- [ ] Complete current state assessment
- [ ] Document all assets and data flows
- [ ] Identify critical resources
- [ ] Perform risk assessment
- [ ] Define Zero Trust architecture
- [ ] Select technology stack
- [ ] Obtain executive approval

### Phase 2: Identity (Weeks 5-8)
- [ ] Deploy identity provider
- [ ] Enable MFA for all users
- [ ] Configure SSO for applications
- [ ] Implement conditional access policies
- [ ] Set up privileged access management
- [ ] Configure JIT access
- [ ] Test identity flows

### Phase 3: Devices (Weeks 9-12)
- [ ] Deploy device management platform
- [ ] Enroll all devices
- [ ] Configure compliance policies
- [ ] Deploy EDR agents
- [ ] Enable device health checks
- [ ] Configure device certificates
- [ ] Test device trust

### Phase 4: Network (Weeks 13-16)
- [ ] Deploy ZTNA solution
- [ ] Implement micro-segmentation
- [ ] Configure network policies
- [ ] Enable traffic inspection
- [ ] Deploy SD-WAN (if needed)
- [ ] Test network isolation
- [ ] Measure performance impact

### Phase 5: Data (Weeks 17-20)
- [ ] Deploy data classification tools
- [ ] Classify all data
- [ ] Configure DLP policies
- [ ] Enable encryption at rest
- [ ] Enable encryption in transit
- [ ] Configure data access controls
- [ ] Test data protection

### Phase 6: Monitoring (Weeks 21-24)
- [ ] Deploy SIEM
- [ ] Configure UEBA
- [ ] Set up dashboards
- [ ] Configure alerting
- [ ] Test incident response
- [ ] Train security team
- [ ] Document procedures

### Phase 7: Optimization (Weeks 25+)
- [ ] Collect metrics
- [ ] Analyze performance
- [ ] Tune policies
- [ ] Optimize user experience
- [ ] Continuous improvement
- [ ] Regular assessments

---

## Next Steps

1. Review [Best Practices](./best-practices.md)
2. Explore [Code Examples](../examples/)
3. Run [Deployment Scripts](../tools/)
4. Customize for your environment

---

**Document Version**: 1.0.0  
**Last Updated**: December 2024

