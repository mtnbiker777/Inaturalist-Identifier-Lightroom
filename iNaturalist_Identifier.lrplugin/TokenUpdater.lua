-- Step 1: Lightroom SDK imports
local LrPrefs = import("LrPrefs")
local LrDialogs = import("LrDialogs")
local LrView = import("LrView")
local LrTasks = import("LrTasks")
local LrFunctionContext = import("LrFunctionContext")

local logger = require("Logger")

-- Detect platform in a Lightroom-safe way using _PLUGIN.path
local WIN_ENV = false
local MAC_ENV = false
do
	local pluginPath = (_PLUGIN and _PLUGIN.path) or ""
	if pluginPath ~= "" then
		if pluginPath:find("\\") then
			WIN_ENV = true
		elseif pluginPath:sub(1, 1) == "/" then
			MAC_ENV = true
		end
	end
end

-- Step 2: Function to check if token is fresh (<24h old)
local function isTokenFresh()
	local prefs = LrPrefs.prefsForPlugin()
	if not prefs.token or prefs.token == "" then
		return false
	end
	local timestamp = prefs.tokenTimestamp or 0
	local age = os.time() - timestamp
	logger.logMessage("[TokenUpdater] Token age in seconds: " .. tostring(age))
	return age <= 24 * 3600
end

-- Step 3: Function to get token status text for UI display
local function getTokenStatusText()
	local prefs = LrPrefs.prefsForPlugin()
	if not prefs.token or prefs.token == "" then
		return LOC("$$$/iNat/TokenStatus/None=No token available.")
	end
	if isTokenFresh() then
		return LOC("$$$/iNat/TokenStatus/Valid=Token is fresh and valid (less than 24h old).")
	else
		return LOC("$$$/iNat/TokenStatus/Expired=Token expired. Please refresh.")
	end
end

-- Step 4: Function to run token update UI (with optional completion callback)
local function runUpdateTokenScript(onSuccessCallback)
	LrTasks.startAsyncTask(function()
		LrFunctionContext.callWithContext("TokenUpdaterDialog", function(context)
			local prefs = LrPrefs.prefsForPlugin()
			local f = LrView.osFactory()
			local props = { token = prefs.token or "" }
			local saved = false

			local function openTokenPage()
				local url = "https://www.inaturalist.org/users/api_token"
				local openCommand
				if WIN_ENV then
					openCommand = 'start "" "' .. url .. '"'
				elseif MAC_ENV then
					openCommand = 'open "' .. url .. '"'
				else
					openCommand = 'xdg-open "' .. url .. '"'
				end
				logger.logMessage("[TokenUpdater] Opening token page with command: " .. openCommand)
				LrTasks.execute(openCommand)
			end

			local contents

			contents = f:column({
				bind_to_object = props,
				spacing = f:control_spacing(),

				f:static_text({
					title = LOC(
						"$$$/iNat/TokenDialog/Instruction=Please paste your iNaturalist token (valid for 24 hours):"
					),
					width = 400,
				}),

				f:edit_field({
					value = LrView.bind("token"),
					width_in_chars = 80,
				}),

				f:row({
					f:push_button({
						title = LOC("$$$/iNat/TokenDialog/OpenPage=Open token generation page"),
						action = openTokenPage,
					}),

					f:push_button({
						title = LOC("$$$/iNat/TokenDialog/Save=Save token"),
						action = function()
							local trimmed = (props.token or ""):match("^%s*(.-)%s*$")
							if trimmed == "" then
								LrDialogs.message(
									LOC("$$$/iNat/PluginName=iNaturalist Identification"),
									"Please paste a valid token before saving.",
									"warning"
								)
								return
							end
							prefs.token = trimmed
							prefs.tokenTimestamp = os.time()
							saved = true
							logger.logMessage(
								"[TokenUpdater] Token saved. Timestamp updated to " .. tostring(prefs.tokenTimestamp)
							)
							LrDialogs.stopModalWithResult(contents, "ok")
						end,
					}),
				}),
			})

			local result = LrDialogs.presentModalDialog({
				title = LOC("$$$/iNat/TokenDialog/Title=iNaturalist Token Setup"),
				contents = contents,
				actionVerb = LOC("$$$/iNat/Dialog/Close=Close"),
			})

			logger.logMessage(
				"[TokenUpdater] Dialog closed (result=" .. tostring(result) .. ", saved=" .. tostring(saved) .. ")"
			)

			if saved and type(onSuccessCallback) == "function" then
				logger.logMessage("[TokenUpdater] Token updated; resuming identification workflow.")
				onSuccessCallback()
			end
		end)
	end)
end

-- Step 6: Export functions
return {
	runUpdateTokenScript = runUpdateTokenScript,
	isTokenFresh = isTokenFresh,
	getTokenStatusText = getTokenStatusText,
}