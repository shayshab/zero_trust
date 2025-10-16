/**
 * Zero Trust API Gateway Implementation
 * Express.js middleware for enforcing Zero Trust principles
 */

const express = require('express');
const jwt = require('jsonwebtoken');
const rateLimit = require('express-rate-limit');
const helmet = require('helmet');
const cors = require('cors');
const crypto = require('crypto');

// Configuration
const config = {
    jwtSecret: process.env.JWT_SECRET || 'your-secret-key',
    jwtExpiration: '1h',
    rateLimitWindow: 15 * 60 * 1000, // 15 minutes
    rateLimitMax: 100, // 100 requests per window
    trustThreshold: 70,
    mfaRequired: true
};

// Risk scoring configuration
const riskFactors = {
    mfaNotEnabled: 30,
    deviceNotCompliant: 40,
    unusualLocation: 25,
    unusualTime: 15,
    highPrivilegeAccess: 20,
    suspiciousPattern: 50
};

/**
 * Risk Assessment Middleware
 * Evaluates request risk based on multiple factors
 */
function riskAssessment(req, res, next) {
    let riskScore = 0;
    const riskReasons = [];
    
    // Get user context from JWT
    const user = req.user;
    const device = req.device;
    const requestContext = {
        ip: req.ip,
        userAgent: req.get('user-agent'),
        timestamp: new Date(),
        location: req.get('x-geo-location')
    };
    
    // Factor 1: MFA Status
    if (!user.mfaEnabled) {
        riskScore += riskFactors.mfaNotEnabled;
        riskReasons.push('MFA not enabled');
    }
    
    // Factor 2: Device Compliance
    if (!device || !device.compliant) {
        riskScore += riskFactors.deviceNotCompliant;
        riskReasons.push('Device not compliant');
    }
    
    // Factor 3: Device Trust Score
    if (device && device.trustScore < 70) {
        riskScore += 25;
        riskReasons.push(`Low device trust score: ${device.trustScore}`);
    }
    
    // Factor 4: Unusual Location
    if (requestContext.location) {
        const lastKnownLocation = user.lastKnownLocation;
        if (lastKnownLocation && !isLocationNormal(requestContext.location, lastKnownLocation)) {
            riskScore += riskFactors.unusualLocation;
            riskReasons.push('Unusual location detected');
        }
    }
    
    // Factor 5: Unusual Time
    const hour = requestContext.timestamp.getHours();
    if (hour < 6 || hour > 22) {
        riskScore += riskFactors.unusualTime;
        riskReasons.push('Access outside normal hours');
    }
    
    // Factor 6: High Privilege Access
    if (req.path.includes('/admin') || req.path.includes('/api/v1/admin')) {
        riskScore += riskFactors.highPrivilegeAccess;
        riskReasons.push('High privilege resource access');
    }
    
    // Factor 7: Suspicious Patterns
    if (isSuspiciousPattern(req)) {
        riskScore += riskFactors.suspiciousPattern;
        riskReasons.push('Suspicious activity pattern detected');
    }
    
    // Attach risk assessment to request
    req.riskAssessment = {
        score: riskScore,
        reasons: riskReasons,
        threshold: config.trustThreshold,
        decision: riskScore > config.trustThreshold ? 'DENY' : 'ALLOW'
    };
    
    // Log risk assessment
    logRiskAssessment(req);
    
    next();
}

/**
 * Zero Trust Authorization Middleware
 * Enforces least privilege and conditional access
 */
function zeroTrustAuth(req, res, next) {
    // Check if request passed risk assessment
    if (req.riskAssessment && req.riskAssessment.decision === 'DENY') {
        return res.status(403).json({
            error: 'Access Denied',
            reason: 'High risk assessment',
            details: req.riskAssessment.reasons,
            requestId: req.requestId
        });
    }
    
    // Verify JWT token
    const token = req.headers.authorization?.split(' ')[1];
    
    if (!token) {
        return res.status(401).json({
            error: 'Unauthorized',
            reason: 'No authentication token provided'
        });
    }
    
    try {
        const decoded = jwt.verify(token, config.jwtSecret);
        req.user = decoded;
        
        // Verify MFA for sensitive operations
        if (config.mfaRequired && !decoded.mfaVerified) {
            return res.status(403).json({
                error: 'MFA Required',
                reason: 'Multi-factor authentication required for this operation'
            });
        }
        
        // Check user permissions
        if (!hasPermission(decoded, req.path, req.method)) {
            return res.status(403).json({
                error: 'Forbidden',
                reason: 'Insufficient permissions'
            });
        }
        
        next();
    } catch (error) {
        return res.status(401).json({
            error: 'Unauthorized',
            reason: 'Invalid or expired token'
        });
    }
}

/**
 * Device Trust Verification Middleware
 */
function deviceTrustVerification(req, res, next) {
    const deviceId = req.headers['x-device-id'];
    const deviceToken = req.headers['x-device-token'];
    
    if (!deviceId || !deviceToken) {
        return res.status(403).json({
            error: 'Device Verification Required',
            reason: 'Device ID and token required'
        });
    }
    
    // Verify device token
    verifyDeviceToken(deviceId, deviceToken)
        .then(device => {
            if (!device) {
                return res.status(403).json({
                    error: 'Device Not Trusted',
                    reason: 'Device verification failed'
                });
            }
            
            // Check device compliance
            if (!device.compliant) {
                return res.status(403).json({
                    error: 'Device Not Compliant',
                    reason: 'Device does not meet compliance requirements',
                    details: device.complianceIssues
                });
            }
            
            // Check device trust score
            if (device.trustScore < config.trustThreshold) {
                return res.status(403).json({
                    error: 'Low Device Trust',
                    reason: `Device trust score (${device.trustScore}) below threshold (${config.trustThreshold})`
                });
            }
            
            req.device = device;
            next();
        })
        .catch(error => {
            console.error('Device verification error:', error);
            return res.status(500).json({
                error: 'Internal Server Error',
                reason: 'Device verification failed'
            });
        });
}

/**
 * Rate Limiting with Adaptive Behavior
 */
function adaptiveRateLimit(req, res, next) {
    const user = req.user;
    const riskScore = req.riskAssessment?.score || 0;
    
    // Adjust rate limit based on risk
    let maxRequests = config.rateLimitMax;
    
    if (riskScore > 50) {
        maxRequests = Math.floor(maxRequests / 2); // Reduce by 50%
    }
    
    if (riskScore > 70) {
        maxRequests = Math.floor(maxRequests / 4); // Reduce by 75%
    }
    
    const limiter = rateLimit({
        windowMs: config.rateLimitWindow,
        max: maxRequests,
        message: {
            error: 'Too Many Requests',
            reason: 'Rate limit exceeded',
            retryAfter: config.rateLimitWindow / 1000
        },
        standardHeaders: true,
        legacyHeaders: false,
        keyGenerator: (req) => {
            return `${req.user?.userId || req.ip}`;
        }
    });
    
    limiter(req, res, next);
}

/**
 * Data Loss Prevention Middleware
 */
function dataLossPrevention(req, res, next) {
    // Check request body for sensitive data
    if (req.body) {
        const sensitivePatterns = [
            /\b\d{3}-\d{2}-\d{4}\b/, // SSN
            /\b\d{4}[\s-]?\d{4}[\s-]?\d{4}[\s-]?\d{4}\b/, // Credit card
            /[Aa][Pp][Ii][_\-]?[Kk][Ee][Yy][\s=:]+[A-Za-z0-9]{20,}/ // API key
        ];
        
        const bodyStr = JSON.stringify(req.body);
        
        for (const pattern of sensitivePatterns) {
            if (pattern.test(bodyStr)) {
                // Log potential data loss
                logSecurityEvent({
                    type: 'DLP_VIOLATION',
                    userId: req.user?.userId,
                    ip: req.ip,
                    path: req.path,
                    pattern: pattern.toString()
                });
                
                return res.status(400).json({
                    error: 'Bad Request',
                    reason: 'Request contains potentially sensitive data',
                    details: 'Data loss prevention policy violation'
                });
            }
        }
    }
    
    next();
}

/**
 * Audit Logging Middleware
 */
function auditLog(req, res, next) {
    const startTime = Date.now();
    
    // Generate unique request ID
    req.requestId = crypto.randomBytes(16).toString('hex');
    
    // Log request
    console.log(`[AUDIT] ${req.method} ${req.path} - Request ID: ${req.requestId}`);
    
    // Override res.end to log response
    const originalEnd = res.end;
    res.end = function(...args) {
        const duration = Date.now() - startTime;
        
        logSecurityEvent({
            type: 'API_ACCESS',
            requestId: req.requestId,
            method: req.method,
            path: req.path,
            userId: req.user?.userId,
            deviceId: req.device?.deviceId,
            ip: req.ip,
            statusCode: res.statusCode,
            duration: duration,
            riskScore: req.riskAssessment?.score,
            decision: req.riskAssessment?.decision
        });
        
        originalEnd.apply(res, args);
    };
    
    next();
}

// Helper Functions

function isLocationNormal(currentLocation, lastKnownLocation) {
    // Simple distance calculation (in production, use proper geolocation)
    const distance = calculateDistance(currentLocation, lastKnownLocation);
    return distance < 500; // Within 500km is normal
}

function calculateDistance(loc1, loc2) {
    // Simplified distance calculation
    const [lat1, lon1] = loc1.split(',').map(Number);
    const [lat2, lon2] = loc2.split(',').map(Number);
    
    const R = 6371; // Earth's radius in km
    const dLat = (lat2 - lat1) * Math.PI / 180;
    const dLon = (lon2 - lon1) * Math.PI / 180;
    
    const a = Math.sin(dLat/2) * Math.sin(dLat/2) +
              Math.cos(lat1 * Math.PI / 180) * Math.cos(lat2 * Math.PI / 180) *
              Math.sin(dLon/2) * Math.sin(dLon/2);
    
    const c = 2 * Math.atan2(Math.sqrt(a), Math.sqrt(1-a));
    return R * c;
}

function isSuspiciousPattern(req) {
    // Detect suspicious patterns
    const suspiciousPatterns = [
        /\.\./, // Directory traversal
        /<script/i, // XSS attempt
        /union.*select/i, // SQL injection
        /eval\(/i, // Code injection
        /base64/i // Encoding attempts
    ];
    
    const url = req.url;
    const body = JSON.stringify(req.body || {});
    
    for (const pattern of suspiciousPatterns) {
        if (pattern.test(url) || pattern.test(body)) {
            return true;
        }
    }
    
    return false;
}

function hasPermission(user, path, method) {
    // Simple permission check (in production, use proper RBAC/ABAC)
    const userRole = user.role;
    
    // Admin can access everything
    if (userRole === 'admin') {
        return true;
    }
    
    // User can only access user endpoints
    if (path.startsWith('/api/v1/users/') && method === 'GET') {
        return userRole === 'user' || userRole === 'admin';
    }
    
    // Only admins can access admin endpoints
    if (path.startsWith('/api/v1/admin')) {
        return userRole === 'admin';
    }
    
    return true;
}

async function verifyDeviceToken(deviceId, deviceToken) {
    // In production, verify against device management system
    // This is a mock implementation
    return {
        deviceId: deviceId,
        compliant: true,
        trustScore: 85,
        complianceIssues: []
    };
}

function logRiskAssessment(req) {
    console.log('[RISK]', {
        requestId: req.requestId,
        userId: req.user?.userId,
        riskScore: req.riskAssessment.score,
        decision: req.riskAssessment.decision,
        reasons: req.riskAssessment.reasons
    });
}

function logSecurityEvent(event) {
    // In production, send to SIEM
    console.log('[SECURITY]', JSON.stringify(event));
}

// Express App Setup

const app = express();

// Security headers
app.use(helmet());

// CORS configuration
app.use(cors({
    origin: process.env.ALLOWED_ORIGINS?.split(',') || ['https://app.example.com'],
    credentials: true
}));

// Body parsing
app.use(express.json());
app.use(express.urlencoded({ extended: true }));

// Middleware chain
app.use(auditLog);
app.use(riskAssessment);
app.use(deviceTrustVerification);
app.use(zeroTrustAuth);
app.use(adaptiveRateLimit);
app.use(dataLossPrevention);

// API Routes
app.get('/api/v1/health', (req, res) => {
    res.json({ status: 'healthy', timestamp: new Date().toISOString() });
});

app.get('/api/v1/users/:userId', (req, res) => {
    res.json({
        userId: req.params.userId,
        name: 'John Doe',
        email: 'john.doe@example.com'
    });
});

app.get('/api/v1/admin/users', (req, res) => {
    res.json({
        users: [
            { id: 1, name: 'User 1' },
            { id: 2, name: 'User 2' }
        ]
    });
});

// Error handling
app.use((err, req, res, next) => {
    console.error('Error:', err);
    res.status(500).json({
        error: 'Internal Server Error',
        requestId: req.requestId
    });
});

// Start server
const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
    console.log(`Zero Trust API Gateway listening on port ${PORT}`);
});

module.exports = app;

