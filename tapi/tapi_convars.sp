ConVar g_cvEnableCarendLegacy;

void CreateConVars()
{
	g_cvEnableCarendLegacy = CreateConVar(
		"tapi_enablecarendlegacy",
		"1",
		"DISABLING THIS FEATURE IS NO LONGER NECESSARY! Enables the \"carend.wav\" sound that plays at the end of carnage rounds if not set to 0. Disabling this has minor visual downsides, such as the winner name being \"[REDACTED]\". To remedy this, the winner is placed in chat.",
		_,
		true,
		0.0
	);
	TCR_CreateConVars();
}