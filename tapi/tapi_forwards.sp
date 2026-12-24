public void OnMapStart()
{
    g_PlayerResourceEntity = GetPlayerResourceEntity();
	TCR_OnMapStart();
}

public void OnClientConnected(int client)
{
    g_HasPseudoOverride[client] = false;
}

public void OnClientDisconnect(int client)
{
	g_HasPseudoOverride[client] = false;
	if(ClientCount() <= 1)
        KickFakeClients();
	TCR_OnClientDisconnect(client);
}

public void OnAllPluginsLoaded()
{
	//detect old treason_customroles.smx
	if(LibraryExists("Treason Custom Roles") || FindPluginByFile("treason_customroles.smx") != null)
		SetFailState("Outdated treason_customroles.smx detected! TCR is now included in treason_api.smx. Remove treason_customroles.smx and UPDATE TAPI!");
}

public Action OnClientPreAdminCheck(int client)
{
	TCR_OnClientPreAdminCheck(client);
}

public void OnClientPutInServer(int client)
{
	
	if(g_cvRestartGameOnPlayerJoinBots.IntValue == 1 )
	{
		int players = 0;
		for(int client = 1; client <= MaxClients; client++)
			if(IsClientInGame(client) && !IsFakeClient(client))
				players++;
		if(players == 1)
			ServerCommand("mp_restartgame 3");
	}
	TCR_OnClientPutInServer(client);
}

public void OnEntityCreated(int entity, const char[] classname)
{
	TCR_OnEntityCreated(entity, classname);
}
