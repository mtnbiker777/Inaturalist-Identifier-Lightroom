-- Step 1: Imports
local LrPrefs = import("LrPrefs")
local logger = require("Logger")

-- Step 2: Check token freshness (<24h)
local function isTokenValid()
	local prefs = LrPrefs.prefsForPlugin()
	local token = prefs.token
	local timestamp = prefs.tokenTimestamp or 0

	if not token or token == "" then
		local msg = LOC("$$$/iNat/Log/TokenMissing=⛔ No token found in Lightroom preferences.")
		logger.logMessage("[VerificationToken] " .. msg)
		return false, msg
	end

	local age = os.time() - timestamp
	logger.logMessage("[VerificationToken] Token age (seconds): " .. tostring(age))

	if age <= 24 * 3600 then
		local msg = "Token is fresh and valid (less than 24 hours old)."
		logger.logMessage("[VerificationToken] " .. msg)
		return true, msg
	else
		local msg = LOC("$$$/iNat/Log/TokenExpired=❌ Token expired or older than 24 hours. Please refresh.")
		logger.logMessage("[VerificationToken] " .. msg)
		return false, msg
	end
end

-- Step 3: Export function
return {
	isTokenValid = isTokenValid,
}