ConVar g_cvDebug;
ConVar g_cvMinCustomRolesTraitor;
ConVar g_cvMinCustomRolesInnocent;
ConVar g_cvMinCustomRolesSolo;
ConVar g_cvMaxCustomRolesTraitor;
ConVar g_cvMaxCustomRolesInnocent;
ConVar g_cvMaxCustomRolesSolo;
ConVar g_cvAction1Key;
ConVar g_cvDataForceWinActive;
ConVar g_cvIgnoreWinConditions;
ConVar g_cvKarmaKillConfirmedTeammate;
ConVar g_cvKarmaKillUnconfirmedTeammate;

void TCR_CreateConVars()
{
	g_cvDebug = CreateConVar("tapi_debug", "1", "Displays extra debugging messages in the server console when set to 1. Primarily intended for custom role development.");
	g_cvEnableCarendLegacy = FindConVar("tapi_enablecarendlegacy");
	g_cvIgnoreWinConditions = FindConVar("mp_ignore_round_win_conditions");
	g_cvKarmaKillConfirmedTeammate = FindConVar("t_karma_kill_confirmed_teammate");
	g_cvKarmaKillUnconfirmedTeammate = FindConVar("t_karma_kill_unconfirmed_teammate");
	
	g_cvDataForceWinActive = CreateConVar("tapi_data_g_forceWinActive", "0", "Provides the sate of g_forceWinActive to other plugins.", FCVAR_SPONLY);

	g_cvAction1Key = CreateConVar("tapi_keybind1", "6", "The key used to forcebind console command \"tapi_action1\" for all clients.");
	g_cvMinCustomRolesTraitor = CreateConVar("tapi_cr_min_traitor", "1", "The minimum amount of custom traitor-roles to consider assigning to traitors at round start, when possible.", _, true, 0.0);
	g_cvMinCustomRolesInnocent = CreateConVar("tapi_cr_min_innocent", "1", "The minimum amount of custom innocent-roles to consider assigning to innocents at round start, when possible.", _, true, 0.0);
	g_cvMinCustomRolesSolo = CreateConVar("tapi_cr_min_solo", "1", "The minimum amount of custom solo-roles to consider assigning to innocents at round start, when possible.", _, true, 0.0);
	g_cvMaxCustomRolesTraitor = CreateConVar("tapi_cr_max_traitor", "2", "The maximum amount of custom traitor-roles to consider assigning to traitors at round start, when possible.", _, true, 0.0);
	g_cvMaxCustomRolesInnocent = CreateConVar("tapi_cr_max_innocent", "2", "The maximum amount of custom innocent-roles to consider assigning to innocents at round start, when possible.", _, true, 0.0);
	g_cvMaxCustomRolesSolo = CreateConVar("tapi_cr_max_solo", "1", "The maximum amount of custom solo-roles to consider assigning to innocents at round start, when possible. In any normal game, you likely don't want this to be greater than 1.", _, true, 0.0);
}