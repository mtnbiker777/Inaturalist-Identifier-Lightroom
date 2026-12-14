return {
	-- [Step 1] Display name in Lightroom (localized)
	LrPluginName = LOC("$$$/iNatJG/PluginName=iNaturalist Identification (JG)"),

	-- [Step 2] Unique identifier for the plugin (prevents preference/token collisions)
	LrToolkitIdentifier = "com.mtnbiker777.iNaturalistIdentifier.JG",

	-- [Step 3] Supported Lightroom SDK versions
	LrSdkVersion = 14.0,
	LrSdkMinimumVersion = 10.0,

	-- [Step 4] Link to plugin information website
	LrPluginInfoUrl = "https://github.com/mtnbiker777/Inaturalist-Identifier-Lightroom",

	-- [Step 5] Script launched from the "File > Export" menu
	LrExportMenuItems = {
		{
			title = LOC("$$$/iNatJG/MenuItem=Identify wildlife via iNaturalist (JG)"),
			file = "main.lua",
		},
	},
	-- [Step 6] Interface for the Plugin Manager
	LrPluginInfoProvider = "PluginInfoProvider.lua",
	-- [Step 7] Plugin type
	LrPluginType = "export",
	-- [Step 8] Plugin version number
	VERSION = {
		major = 2,
		minor = 2,
		revision = 0,
		build = 0,
	},
}