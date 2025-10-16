#!/bin/bash
###############################################################################
# Zero Trust Device Compliance Check Script
# This script verifies device compliance and generates a trust score
###############################################################################

set -e

# Configuration
COMPLIANCE_THRESHOLD=80
OUTPUT_FILE="/var/log/device-compliance.json"
LOG_FILE="/var/log/device-compliance.log"

# Initialize trust score
TRUST_SCORE=0
MAX_SCORE=100
COMPLIANCE_ISSUES=()

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

###############################################################################
# Logging Functions
###############################################################################

log_info() {
    echo -e "${GREEN}[INFO]${NC} $1" | tee -a "$LOG_FILE"
}

log_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1" | tee -a "$LOG_FILE"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1" | tee -a "$LOG_FILE"
}

###############################################################################
# Compliance Check Functions
###############################################################################

check_os_version() {
    log_info "Checking OS version..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [ -f /etc/os-release ]; then
            . /etc/os-release
            OS=$NAME
            VERSION=$VERSION_ID
        fi
        
        # Check if OS is supported and up to date
        if [[ "$OS" == "Ubuntu" ]]; then
            if [[ $(echo "$VERSION >= 20.04" | bc -l) -eq 1 ]]; then
                log_info "✓ OS version compliant: $OS $VERSION"
                ((TRUST_SCORE += 10))
            else
                log_warning "✗ OS version outdated: $OS $VERSION"
                COMPLIANCE_ISSUES+=("OS version outdated")
            fi
        elif [[ "$OS" == "CentOS Linux" ]] || [[ "$OS" == "Red Hat Enterprise Linux" ]]; then
            if [[ $(echo "$VERSION >= 8.0" | bc -l) -eq 1 ]]; then
                log_info "✓ OS version compliant: $OS $VERSION"
                ((TRUST_SCORE += 10))
            else
                log_warning "✗ OS version outdated: $OS $VERSION"
                COMPLIANCE_ISSUES+=("OS version outdated")
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        OS_VERSION=$(sw_vers -productVersion)
        MAJOR_VERSION=$(echo "$OS_VERSION" | cut -d. -f1)
        MINOR_VERSION=$(echo "$OS_VERSION" | cut -d. -f2)
        
        if [[ $MAJOR_VERSION -ge 12 ]] || [[ $MAJOR_VERSION -eq 11 && $MINOR_VERSION -ge 6 ]]; then
            log_info "✓ macOS version compliant: $OS_VERSION"
            ((TRUST_SCORE += 10))
        else
            log_warning "✗ macOS version outdated: $OS_VERSION"
            COMPLIANCE_ISSUES+=("macOS version outdated")
        fi
    fi
}

check_security_updates() {
    log_info "Checking for security updates..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if command -v apt &> /dev/null; then
            # Ubuntu/Debian
            UPDATES=$(apt list --upgradable 2>/dev/null | grep -c security || true)
            if [ "$UPDATES" -eq 0 ]; then
                log_info "✓ No pending security updates"
                ((TRUST_SCORE += 10))
            else
                log_warning "✗ $UPDATES security updates pending"
                COMPLIANCE_ISSUES+=("Security updates pending: $UPDATES")
                ((TRUST_SCORE += 5))
            fi
        elif command -v yum &> /dev/null; then
            # RHEL/CentOS
            UPDATES=$(yum check-update --security 2>/dev/null | grep -c "security" || true)
            if [ "$UPDATES" -eq 0 ]; then
                log_info "✓ No pending security updates"
                ((TRUST_SCORE += 10))
            else
                log_warning "✗ $UPDATES security updates pending"
                COMPLIANCE_ISSUES+=("Security updates pending: $UPDATES")
                ((TRUST_SCORE += 5))
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # macOS
        SOFTWARE_UPDATE=$(softwareupdate -l 2>&1 | grep -c "recommended" || true)
        if [ "$SOFTWARE_UPDATE" -eq 0 ]; then
            log_info "✓ No pending software updates"
            ((TRUST_SCORE += 10))
        else
            log_warning "✗ Software updates pending"
            COMPLIANCE_ISSUES+=("Software updates pending")
            ((TRUST_SCORE += 5))
        fi
    fi
}

check_firewall() {
    log_info "Checking firewall status..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if command -v ufw &> /dev/null; then
            if ufw status | grep -q "Status: active"; then
                log_info "✓ Firewall (ufw) is active"
                ((TRUST_SCORE += 10))
            else
                log_error "✗ Firewall (ufw) is not active"
                COMPLIANCE_ISSUES+=("Firewall not active")
            fi
        elif command -v firewall-cmd &> /dev/null; then
            if firewall-cmd --state | grep -q "running"; then
                log_info "✓ Firewall (firewalld) is active"
                ((TRUST_SCORE += 10))
            else
                log_error "✗ Firewall (firewalld) is not active"
                COMPLIANCE_ISSUES+=("Firewall not active")
            fi
        elif command -v iptables &> /dev/null; then
            RULES=$(iptables -L -n | wc -l)
            if [ "$RULES" -gt 10 ]; then
                log_info "✓ Firewall (iptables) has rules configured"
                ((TRUST_SCORE += 10))
            else
                log_warning "✗ Firewall (iptables) has minimal rules"
                COMPLIANCE_ISSUES+=("Firewall rules minimal")
                ((TRUST_SCORE += 5))
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        FIREWALL_STATUS=$(/usr/libexec/ApplicationFirewall/socketfilterfw --getglobalstate | grep -o "enabled")
        if [ "$FIREWALL_STATUS" == "enabled" ]; then
            log_info "✓ macOS Firewall is active"
            ((TRUST_SCORE += 10))
        else
            log_error "✗ macOS Firewall is not active"
            COMPLIANCE_ISSUES+=("Firewall not active")
        fi
    fi
}

check_antivirus() {
    log_info "Checking antivirus/EDR status..."
    
    ANTIVIRUS_FOUND=false
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        # Check for common Linux antivirus/EDR
        if command -v clamd &> /dev/null; then
            if systemctl is-active --quiet clamd; then
                log_info "✓ ClamAV is running"
                ANTIVIRUS_FOUND=true
            fi
        elif pgrep -x "crowdstrike" > /dev/null; then
            log_info "✓ CrowdStrike Falcon is running"
            ANTIVIRUS_FOUND=true
        elif pgrep -x "sentinelone" > /dev/null; then
            log_info "✓ SentinelOne is running"
            ANTIVIRUS_FOUND=true
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # Check for macOS antivirus
        if pgrep -x "CrowdStrike" > /dev/null; then
            log_info "✓ CrowdStrike Falcon is running"
            ANTIVIRUS_FOUND=true
        elif pgrep -x "SentinelAgent" > /dev/null; then
            log_info "✓ SentinelOne is running"
            ANTIVIRUS_FOUND=true
        elif pgrep -x "Sophos" > /dev/null; then
            log_info "✓ Sophos is running"
            ANTIVIRUS_FOUND=true
        fi
    fi
    
    if [ "$ANTIVIRUS_FOUND" = true ]; then
        ((TRUST_SCORE += 15))
    else
        log_error "✗ No antivirus/EDR detected"
        COMPLIANCE_ISSUES+=("No antivirus/EDR")
    fi
}

check_disk_encryption() {
    log_info "Checking disk encryption..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if command -v cryptsetup &> /dev/null; then
            if lsblk -o TYPE,NAME | grep -q "crypt"; then
                log_info "✓ Disk encryption detected"
                ((TRUST_SCORE += 15))
            else
                log_warning "✗ No disk encryption detected"
                COMPLIANCE_ISSUES+=("No disk encryption")
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # Check FileVault status
        FV_STATUS=$(fdesetup status | grep -o "On\|Off")
        if [ "$FV_STATUS" == "On" ]; then
            log_info "✓ FileVault is enabled"
            ((TRUST_SCORE += 15))
        else
            log_error "✗ FileVault is not enabled"
            COMPLIANCE_ISSUES+=("FileVault not enabled")
        fi
    fi
}

check_screen_lock() {
    log_info "Checking screen lock configuration..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if command -v gsettings &> /dev/null; then
            IDLE_DELAY=$(gsettings get org.gnome.desktop.session idle-delay | grep -o "[0-9]*")
            if [ "$IDLE_DELAY" -le 300 ]; then
                log_info "✓ Screen lock configured (${IDLE_DELAY}s)"
                ((TRUST_SCORE += 5))
            else
                log_warning "✗ Screen lock timeout too long (${IDLE_DELAY}s)"
                COMPLIANCE_ISSUES+=("Screen lock timeout too long")
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # Check macOS screen lock
        SCREEN_LOCK=$(defaults read com.apple.screensaver askForPassword)
        if [ "$SCREEN_LOCK" == "1" ]; then
            log_info "✓ Screen lock is enabled"
            ((TRUST_SCORE += 5))
        else
            log_warning "✗ Screen lock is not enabled"
            COMPLIANCE_ISSUES+=("Screen lock not enabled")
        fi
    fi
}

check_root_jailbreak() {
    log_info "Checking for root/jailbreak..."
    
    if [[ "$OSTYPE" == "linux-gnu"* ]]; then
        if [ "$EUID" -eq 0 ]; then
            log_warning "✗ Running as root"
            COMPLIANCE_ISSUES+=("Running as root")
            ((TRUST_SCORE -= 20))
        else
            log_info "✓ Not running as root"
        fi
        
        # Check for common jailbreak indicators
        if [ -f "/usr/bin/su" ] && [ -f "/usr/bin/sudo" ]; then
            if [ -w "/usr/bin/su" ] || [ -w "/usr/bin/sudo" ]; then
                log_warning "✗ SUID binaries are writable"
                COMPLIANCE_ISSUES+=("SUID binaries writable")
                ((TRUST_SCORE -= 10))
            fi
        fi
    elif [[ "$OSTYPE" == "darwin"* ]]; then
        # Check for macOS jailbreak
        if [ -d "/Applications/Cydia.app" ] || [ -d "/private/var/lib/apt/" ]; then
            log_error "✗ Jailbreak detected"
            COMPLIANCE_ISSUES+=("Jailbreak detected")
            ((TRUST_SCORE -= 30))
        else
            log_info "✓ No jailbreak detected"
        fi
    fi
}

check_certificate() {
    log_info "Checking device certificate..."
    
    CERT_PATH="/etc/ssl/certs/device.crt"
    if [ -f "$CERT_PATH" ]; then
        # Check certificate expiration
        EXPIRY_DATE=$(openssl x509 -in "$CERT_PATH" -noout -enddate | cut -d= -f2)
        EXPIRY_EPOCH=$(date -d "$EXPIRY_DATE" +%s)
        CURRENT_EPOCH=$(date +%s)
        DAYS_UNTIL_EXPIRY=$(( (EXPIRY_EPOCH - CURRENT_EPOCH) / 86400 ))
        
        if [ "$DAYS_UNTIL_EXPIRY" -gt 30 ]; then
            log_info "✓ Device certificate valid ($DAYS_UNTIL_EXPIRY days remaining)"
            ((TRUST_SCORE += 10))
        else
            log_warning "✗ Device certificate expiring soon ($DAYS_UNTIL_EXPIRY days)"
            COMPLIANCE_ISSUES+=("Certificate expiring: $DAYS_UNTIL_EXPIRY days")
            ((TRUST_SCORE += 5))
        fi
    else
        log_warning "✗ Device certificate not found"
        COMPLIANCE_ISSUES+=("No device certificate")
    fi
}

###############################################################################
# Main Execution
###############################################################################

main() {
    log_info "================================================"
    log_info "Zero Trust Device Compliance Check"
    log_info "Started at: $(date)"
    log_info "================================================"
    
    # Run all compliance checks
    check_os_version
    check_security_updates
    check_firewall
    check_antivirus
    check_disk_encryption
    check_screen_lock
    check_root_jailbreak
    check_certificate
    
    # Calculate compliance status
    COMPLIANCE_STATUS="NON_COMPLIANT"
    if [ "$TRUST_SCORE" -ge "$COMPLIANCE_THRESHOLD" ]; then
        COMPLIANCE_STATUS="COMPLIANT"
    fi
    
    # Generate report
    log_info "================================================"
    log_info "Compliance Check Summary"
    log_info "================================================"
    log_info "Trust Score: $TRUST_SCORE/$MAX_SCORE"
    log_info "Compliance Status: $COMPLIANCE_STATUS"
    
    if [ ${#COMPLIANCE_ISSUES[@]} -gt 0 ]; then
        log_info "Issues Found:"
        for issue in "${COMPLIANCE_ISSUES[@]}"; do
            log_warning "  - $issue"
        done
    fi
    
    # Generate JSON output
    JSON_OUTPUT=$(cat <<EOF
{
  "timestamp": "$(date -Iseconds)",
  "device_id": "$(hostname)",
  "trust_score": $TRUST_SCORE,
  "max_score": $MAX_SCORE,
  "compliance_status": "$COMPLIANCE_STATUS",
  "compliance_threshold": $COMPLIANCE_THRESHOLD,
  "issues": $(printf '%s\n' "${COMPLIANCE_ISSUES[@]}" | jq -R . | jq -s .)
}
EOF
)
    
    echo "$JSON_OUTPUT" > "$OUTPUT_FILE"
    log_info "Report saved to: $OUTPUT_FILE"
    
    log_info "Completed at: $(date)"
    
    # Exit with appropriate code
    if [ "$COMPLIANCE_STATUS" == "COMPLIANT" ]; then
        exit 0
    else
        exit 1
    fi
}

# Run main function
main

