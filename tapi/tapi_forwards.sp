public void OnMapStart()
{
    g_PlayerResourceEntity = GetPlayerResourceEntity();
	
	//TCR
	TCR_OnMapStart();
}

public void OnClientConnected(int client)
{
    g_HasPseudoOverride[client] = false;
}

public void OnClientDisconnect(int client)
{
	g_HasPseudoOverride[client] = false;
	
	//TCR
	TCR_OnClientDisconnect(client);

	if(ClientCount() <= 1)
        KickFakeClients();
}

public void OnAllPluginsLoaded()
{
	//detect old treason_customroles.smx
	if(LibraryExists("Treason Custom Roles") || FindPluginByFile("treason_customroles.smx") != null)
	{
		SetFailState(
            "Outdated treason_customroles.smx detected! TCR is now included in treason_api.smx. Remove treason_customroles.smx and UPDATE TAPI!"
        );
	}
	
	//TCR
	//TCR_OnAllPluginsLoaded();
}

public Action OnClientPreAdminCheck(int client)
{
	//TCR
	TCR_OnClientPreAdminCheck(client);
}

public void OnClientPutInServer(int client)
{
	//TCR
	TCR_OnClientPutInServer(client);
}

public void OnEntityCreated(int entity, const char[] classname)
{
	//TCR
	TCR_OnEntityCreated(entity, classname);
}
