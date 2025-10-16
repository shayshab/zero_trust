#!/usr/bin/env python3
"""
Zero Trust Identity Provider Setup
Example implementation for configuring identity provider with Zero Trust policies
"""

import json
import requests
from typing import Dict, List, Optional
from dataclasses import dataclass, asdict
from datetime import datetime, timedelta

@dataclass
class User:
    """User identity data structure"""
    user_id: str
    email: str
    department: str
    role: str
    security_clearance: str
    mfa_enabled: bool
    last_login: Optional[datetime] = None

@dataclass
class Device:
    """Device trust data structure"""
    device_id: str
    device_type: str
    os_version: str
    compliance_status: bool
    trust_score: int
    last_seen: Optional[datetime] = None

@dataclass
class AccessPolicy:
    """Zero Trust access policy"""
    policy_id: str
    name: str
    description: str
    conditions: Dict
    action: str
    priority: int

class ZeroTrustIdentityProvider:
    """Zero Trust Identity Provider Implementation"""
    
    def __init__(self, api_endpoint: str, api_key: str):
        self.api_endpoint = api_endpoint
        self.api_key = api_key
        self.headers = {
            "Authorization": f"Bearer {api_key}",
            "Content-Type": "application/json"
        }
        
    def enable_mfa_for_user(self, user_id: str, mfa_method: str = "authenticator") -> bool:
        """Enable MFA for a specific user"""
        url = f"{self.api_endpoint}/users/{user_id}/mfa"
        payload = {
            "mfa_method": mfa_method,
            "enabled": True
        }
        
        try:
            response = requests.post(url, json=payload, headers=self.headers)
            response.raise_for_status()
            print(f"✓ MFA enabled for user {user_id} using {mfa_method}")
            return True
        except requests.exceptions.RequestException as e:
            print(f"✗ Failed to enable MFA: {e}")
            return False
    
    def create_conditional_access_policy(self, policy: AccessPolicy) -> bool:
        """Create a conditional access policy"""
        url = f"{self.api_endpoint}/policies"
        payload = asdict(policy)
        
        try:
            response = requests.post(url, json=payload, headers=self.headers)
            response.raise_for_status()
            print(f"✓ Policy created: {policy.name}")
            return True
        except requests.exceptions.RequestException as e:
            print(f"✗ Failed to create policy: {e}")
            return False
    
    def evaluate_access_request(self, user: User, device: Device, 
                               resource: str, action: str) -> Dict:
        """Evaluate an access request based on Zero Trust principles"""
        
        risk_score = 0
        decision = "ALLOW"
        reasons = []
        
        # Check user factors
        if not user.mfa_enabled:
            risk_score += 30
            reasons.append("MFA not enabled")
        
        if user.last_login and (datetime.now() - user.last_login).days > 90:
            risk_score += 20
            reasons.append("Inactive user")
        
        # Check device factors
        if not device.compliance_status:
            risk_score += 40
            reasons.append("Device not compliant")
        
        if device.trust_score < 70:
            risk_score += 25
            reasons.append(f"Low device trust score: {device.trust_score}")
        
        # Check resource sensitivity
        sensitive_resources = ["financial", "customer_data", "admin"]
        if any(sensitive in resource.lower() for sensitive in sensitive_resources):
            risk_score += 15
            reasons.append("Sensitive resource access")
        
        # Make decision
        if risk_score > 70:
            decision = "DENY"
        elif risk_score > 40:
            decision = "CHALLENGE"
            reasons.append("Require additional authentication")
        
        return {
            "decision": decision,
            "risk_score": risk_score,
            "reasons": reasons,
            "user_id": user.user_id,
            "device_id": device.device_id,
            "resource": resource,
            "timestamp": datetime.now().isoformat()
        }
    
    def grant_just_in_time_access(self, user_id: str, resource: str, 
                                  duration_minutes: int = 60) -> Dict:
        """Grant just-in-time (JIT) access to a resource"""
        
        access_token = self._generate_jit_token(user_id, resource, duration_minutes)
        expiry_time = datetime.now() + timedelta(minutes=duration_minutes)
        
        # Log the access grant
        self._log_access_grant(user_id, resource, expiry_time)
        
        return {
            "access_token": access_token,
            "user_id": user_id,
            "resource": resource,
            "granted_at": datetime.now().isoformat(),
            "expires_at": expiry_time.isoformat(),
            "duration_minutes": duration_minutes
        }
    
    def _generate_jit_token(self, user_id: str, resource: str, 
                           duration: int) -> str:
        """Generate a JIT access token"""
        # In production, use proper JWT or similar token generation
        import hashlib
        token_data = f"{user_id}:{resource}:{duration}:{datetime.now().isoformat()}"
        token = hashlib.sha256(token_data.encode()).hexdigest()
        return f"jit_{token}"
    
    def _log_access_grant(self, user_id: str, resource: str, expiry_time: datetime):
        """Log JIT access grant for audit"""
        log_entry = {
            "event_type": "JIT_ACCESS_GRANTED",
            "user_id": user_id,
            "resource": resource,
            "granted_at": datetime.now().isoformat(),
            "expires_at": expiry_time.isoformat()
        }
        print(f"📝 Audit Log: {json.dumps(log_entry, indent=2)}")

def main():
    """Example usage of Zero Trust Identity Provider"""
    
    # Initialize identity provider
    idp = ZeroTrustIdentityProvider(
        api_endpoint="https://idp.example.com/api/v1",
        api_key="your-api-key-here"
    )
    
    # Example 1: Enable MFA for users
    print("\n=== Enabling MFA ===")
    users_to_enable_mfa = ["user1@example.com", "user2@example.com"]
    for user_id in users_to_enable_mfa:
        idp.enable_mfa_for_user(user_id, mfa_method="authenticator")
    
    # Example 2: Create conditional access policies
    print("\n=== Creating Access Policies ===")
    
    # Policy 1: Require MFA for all users
    policy1 = AccessPolicy(
        policy_id="POL-001",
        name="Require MFA for All Users",
        description="Enforce MFA for all user access",
        conditions={
            "users": "all",
            "applications": "all",
            "mfa_required": True
        },
        action="CHALLENGE",
        priority=1
    )
    idp.create_conditional_access_policy(policy1)
    
    # Policy 2: Block legacy authentication
    policy2 = AccessPolicy(
        policy_id="POL-002",
        name="Block Legacy Authentication",
        description="Block legacy authentication protocols",
        conditions={
            "client_app_types": ["exchangeActiveSync", "other"],
            "protocols": ["IMAP", "POP3", "SMTP"]
        },
        action="BLOCK",
        priority=2
    )
    idp.create_conditional_access_policy(policy2)
    
    # Policy 3: Require compliant device
    policy3 = AccessPolicy(
        policy_id="POL-003",
        name="Require Compliant Device",
        description="Only allow access from compliant devices",
        conditions={
            "device_compliance": True,
            "device_trust_score_min": 70
        },
        action="ALLOW",
        priority=3
    )
    idp.create_conditional_access_policy(policy3)
    
    # Example 3: Evaluate access requests
    print("\n=== Access Request Evaluation ===")
    
    # Scenario 1: Low risk access
    user1 = User(
        user_id="user1@example.com",
        email="user1@example.com",
        department="Engineering",
        role="Developer",
        security_clearance="Standard",
        mfa_enabled=True,
        last_login=datetime.now() - timedelta(days=1)
    )
    
    device1 = Device(
        device_id="device-001",
        device_type="Laptop",
        os_version="Windows 11",
        compliance_status=True,
        trust_score=95,
        last_seen=datetime.now()
    )
    
    result1 = idp.evaluate_access_request(user1, device1, "general_app", "read")
    print(f"\nScenario 1 - Low Risk:")
    print(json.dumps(result1, indent=2))
    
    # Scenario 2: High risk access
    user2 = User(
        user_id="user2@example.com",
        email="user2@example.com",
        department="Finance",
        role="Analyst",
        security_clearance="High",
        mfa_enabled=False,
        last_login=datetime.now() - timedelta(days=120)
    )
    
    device2 = Device(
        device_id="device-002",
        device_type="Mobile",
        os_version="Android 10",
        compliance_status=False,
        trust_score=45,
        last_seen=datetime.now() - timedelta(days=30)
    )
    
    result2 = idp.evaluate_access_request(user2, device2, "financial_data", "write")
    print(f"\nScenario 2 - High Risk:")
    print(json.dumps(result2, indent=2))
    
    # Example 4: Just-in-Time access
    print("\n=== Just-In-Time Access ===")
    jit_access = idp.grant_just_in_time_access(
        user_id="admin@example.com",
        resource="production_database",
        duration_minutes=120
    )
    print(json.dumps(jit_access, indent=2))
    
    print("\n✓ Zero Trust Identity Provider setup complete!")

if __name__ == "__main__":
    main()

