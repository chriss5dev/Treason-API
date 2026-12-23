GlobalForward g_RegisterCustomRolesForward;
GlobalForward g_SoloStoppedRoundEndForward;
GlobalForward g_SoloWinForward;
GlobalForward g_ClearRolesForward;
GlobalForward g_AssignedCustomRoleForward;
GlobalForward g_RoundEndForward; // OnTreasonRoundEnd(int winner, int reason)

void TCR_CreateForwards()
{
	g_RegisterCustomRolesForward = new GlobalForward("OnRegisterCustomRoles", ET_Ignore);
	g_SoloStoppedRoundEndForward = new GlobalForward("OnSoloStoppedRoundEnd", ET_Ignore, Param_Cell);
	g_SoloWinForward = new GlobalForward("OnSoloWin", ET_Ignore, Param_Cell, Param_Cell);
	g_ClearRolesForward = new GlobalForward("OnClearCustomRoles", ET_Ignore);
	g_AssignedCustomRoleForward = new GlobalForward("OnClientAssignedCustomRole", ET_Ignore, Param_Cell, Param_Cell);
	g_RoundEndForward = new GlobalForward("OnTreasonRoundEnd", ET_Ignore, Param_Cell, Param_Cell); // OnTreasonRoundEnd(int winner, int reason)
}

void TCR_OnMapStart()
{
	AddFolderToDownloadsTable("models/props_cluesystem/custom");
	AddFolderToDownloadsTable("models/player/custom");
	AddFolderToDownloadsTable("materials/hud/playercard/custom");
	AddFolderToDownloadsTable("materials/models/player/custom");
	AddFolderToDownloadsTable("materials/models/props_cluesystem/custom");
	
	//killcount stuff
	InitKillArrays();
}

Action TCR_OnClientPreAdminCheck(int client)
{
	char action1Key[16];
	g_cvAction1Key.GetString(action1Key, sizeof(action1Key));
	ClientCommand(client, "bind \"%s\" \"tapi_action1\"", action1Key);
	
	if (!IsFakeClient(client))
	{
		QueryClientConVar(client, "cl_downloadfilter", OnDownloadFilterChecked);
	}
	
	if (g_bSendProxyAvailable)
    {
		if(g_cvDebug.BoolValue)
			PrintToServer("[TCR] Debug - Calling SendProxy_Hook for client %d (%N)...", client, client);
        // hook modelindex of clients
        SendProxy_Hook(client, "m_nModelIndex", Prop_Int, Proxy_OnModelIndex);
    }
	
	return Plugin_Continue;
}

void OnDownloadFilterChecked
(
	QueryCookie cookie,
	int client,
	ConVarQueryResult result,
	const char[] cvarName,
	const char[] cvarValue
)
{
	if (!IsClientInGame(client)) {return;}
	
	if (result != ConVarQuery_Okay)
	{
		KickClient(client, "Could not verify your multiplayer download settings");
		return;
	}
	if (!StrEqual(cvarValue, "all", false))
	{
		KickClient(client, "You must allow all custom downloads to play on this server. You can change this under the \"Multiplayer\" settings tab");
		return;
	}
}

void TCR_OnClientPutInServer(int client)
{
	g_ClientRoles[client] = 0;
	g_ClientClasses[client] = 0;
	SDKHook(client, SDKHook_OnTakeDamage, OnTakeDamage);
}

void TCR_OnClientDisconnect(int client)
{
	g_ClientRoles[client] = 0;
	g_ClientClasses[client] = 0;
	SDKUnhook(client, SDKHook_OnTakeDamage, OnTakeDamage);
}

void TCR_OnEntityCreated(int entity, const char[] classname)
{
	if (!StrEqual(classname, "prop_physics")) {return;}

	RequestFrame(CheckNewPropPhysics, EntIndexToEntRef(entity));
}

void CheckNewPropPhysics(any ref)
{
	int entity = EntRefToEntIndex(ref);

	if (entity == INVALID_ENT_REFERENCE || !IsValidEntity(entity))
		return;

	char model[PLATFORM_MAX_PATH];
	GetEntPropString(entity, Prop_Data, "m_ModelName", model, sizeof(model));

	if (!StrEqual(model, "models/props_cluesystem/pole.mdl", false))
		return;

	if(g_cvDebug.BoolValue)
		PrintToServer("[TCR] Debug - Calling HandlePoleEntity on entity %d...", entity);
	HandlePoleEntity(entity);
}
