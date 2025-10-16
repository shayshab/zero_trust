# Zero Trust Quick Reference Guide

## 🎯 Core Principles

1. **Verify Explicitly** - Always authenticate and authorize
2. **Least Privilege** - Grant minimum necessary access
3. **Assume Breach** - Design defensively

## 🔑 Key Concepts

### Identity
- Multi-factor authentication (MFA) required
- Single Sign-On (SSO) for seamless access
- Conditional access policies
- Just-in-time (JIT) privileged access

### Devices
- Device health verification
- Compliance checking
- Trust scoring (threshold: 70+)
- Certificate-based authentication

### Network
- Micro-segmentation
- Zero Trust Network Access (ZTNA)
- Software-defined perimeter
- East-west traffic control

### Data
- Classification (Public, Internal, Confidential, Restricted)
- Encryption at rest and in transit
- Data Loss Prevention (DLP)
- Access based on sensitivity

### Monitoring
- Continuous security assessment
- User and Entity Behavior Analytics (UEBA)
- Real-time threat detection
- Automated incident response

## 📊 Risk Scoring

### Risk Factors
- MFA not enabled: +30
- Device not compliant: +40
- Low device trust: +25
- Unusual location: +25
- Unusual time: +15
- High privilege access: +20
- Suspicious pattern: +50

### Decision Matrix
- **Score 0-40**: ALLOW
- **Score 41-70**: CHALLENGE (require additional auth)
- **Score 71-100**: DENY

## 🛠️ Common Commands

### Identity Provider
```bash
# Enable MFA for user
az ad user update --id user@domain.com --strong-authentication-requirements $mfa

# Create conditional access policy
az ad policy create --display-name "Require MFA" --rules @policy.json
```

### Network Segmentation
```bash
# Apply network policies
kubectl apply -f network-segmentation.yaml

# Deploy Istio
istioctl install --set values.defaultRevision=default

# Enable mTLS
kubectl apply -f - <<EOF
apiVersion: security.istio.io/v1beta1
kind: PeerAuthentication
metadata:
  name: default
spec:
  mtls:
    mode: STRICT
EOF
```

### Device Management
```bash
# Check device compliance
bash device-compliance-check.sh

# View compliance report
cat /var/log/device-compliance.json
```

### Monitoring
```bash
# Check Elasticsearch
curl http://localhost:9200/_cluster/health

# Check Prometheus
curl http://localhost:9090/api/v1/query?query=up

# Check Grafana
open http://localhost:3000
```

## 📝 Policy Templates

### Conditional Access Policy
```json
{
  "displayName": "Require MFA",
  "state": "enabled",
  "conditions": {
    "applications": { "includeApplications": ["All"] },
    "users": { "includeUsers": ["All"] }
  },
  "grantControls": {
    "operator": "AND",
    "builtInControls": ["mfa"]
  }
}
```

### Network Policy
```yaml
apiVersion: networking.k8s.io/v1
kind: NetworkPolicy
metadata:
  name: allow-web-to-app
spec:
  podSelector:
    matchLabels:
      tier: web
  policyTypes:
  - Egress
  egress:
  - to:
    - podSelector:
        matchLabels:
          tier: application
    ports:
    - protocol: TCP
      port: 8080
```

### Device Compliance Policy
```json
{
  "displayName": "Zero Trust Compliance",
  "platform": "Windows10AndLater",
  "requirePassword": true,
  "requireBitLocker": true,
  "requireSecureBoot": true,
  "requireTPM": true,
  "requireAntivirus": true,
  "requireFirewall": true
}
```

## 🔍 Troubleshooting

### Authentication Issues
```bash
# Check user MFA status
az ad user show --id user@domain.com

# Verify device registration
az ad device list --display-name "device-name"

# Check access policies
az ad conditional-access policy list
```

### Network Issues
```bash
# Check network policies
kubectl get networkpolicies -A

# Test connectivity
kubectl run test-pod --image=busybox --rm -it -- ping 8.8.8.8

# View Istio configuration
istioctl proxy-config cluster <pod-name>
```

### Device Issues
```bash
# Check device compliance
bash device-compliance-check.sh

# View device logs
tail -f /var/log/device-compliance.log

# Check device certificate
openssl x509 -in /etc/ssl/certs/device.crt -text -noout
```

## 📈 Success Metrics

### Security
- Incident reduction: 50%
- MTTD: < 15 minutes
- MTTR: < 1 hour
- Zero data breaches

### Operational
- Auth success rate: > 99%
- Login time: < 5 seconds
- System availability: 99.9%
- User satisfaction: > 4/5

### Business
- Cost reduction: 50%
- Efficiency gain: 20%
- Time to access: 90% reduction

## 🚨 Incident Response

### High Risk Detection
1. **Alert**: System detects high risk score (>70)
2. **Block**: Access denied automatically
3. **Log**: Event logged to SIEM
4. **Notify**: Security team alerted
5. **Investigate**: Review risk factors
6. **Remediate**: Fix compliance issues
7. **Resume**: Grant access after remediation

### Device Non-Compliance
1. **Detect**: Compliance check fails
2. **Alert**: User and admin notified
3. **Restrict**: Limited access granted
4. **Remediate**: Fix compliance issues
5. **Verify**: Re-run compliance check
6. **Restore**: Full access restored

## 🔐 Security Checklist

### Identity
- [ ] MFA enabled for all users
- [ ] SSO configured for all apps
- [ ] Conditional access policies active
- [ ] JIT access for privileged accounts
- [ ] Regular access reviews scheduled

### Devices
- [ ] All devices enrolled in MDM
- [ ] Compliance policies enforced
- [ ] EDR agents deployed
- [ ] Device certificates issued
- [ ] Trust scores > 70

### Network
- [ ] Micro-segmentation implemented
- [ ] Network policies applied
- [ ] ZTNA deployed
- [ ] East-west traffic controlled
- [ ] VPN replaced with ZTNA

### Data
- [ ] Data classified
- [ ] Encryption enabled
- [ ] DLP policies active
- [ ] Access controls enforced
- [ ] Regular audits scheduled

### Monitoring
- [ ] SIEM operational
- [ ] UEBA configured
- [ ] Dashboards created
- [ ] Alerting configured
- [ ] Incident response tested

## 📚 Documentation Links

- [README](README.md) - Project overview
- [Theoretical Foundations](docs/theoretical-foundations.md) - Zero Trust theory
- [Technical Implementation](docs/technical-implementation.md) - Implementation guide
- [Best Practices](docs/best-practices.md) - Best practices
- [Project Summary](PROJECT_SUMMARY.md) - Complete summary

## 🆘 Emergency Contacts

### Security Team
- Email: security@company.com
- Phone: +1-XXX-XXX-XXXX
- Slack: #security-incidents

### IT Support
- Email: it-support@company.com
- Phone: +1-XXX-XXX-XXXX
- Portal: https://support.company.com

### On-Call Engineer
- Phone: +1-XXX-XXX-XXXX
- PagerDuty: https://company.pagerduty.com

## 🔗 Quick Links

### Tools
- Identity Provider: https://idp.company.com
- Device Management: https://mdm.company.com
- SIEM Dashboard: https://siem.company.com
- Monitoring: https://monitoring.company.com

### Documentation
- Internal Wiki: https://wiki.company.com
- Knowledge Base: https://kb.company.com
- Training Portal: https://training.company.com

---

**Version**: 1.0.0  
**Last Updated**: December 2024

