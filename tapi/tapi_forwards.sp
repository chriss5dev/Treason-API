public void OnMapStart()
{
    g_PlayerResourceEntity = GetPlayerResourceEntity();
	for(int i = 1; i <= MaxClients; i++)
		if(IsClientInGame(i))
			ClientCommand(i, "snd_restart");
	TCR_OnMapStart();
}

public void OnClientConnected(int client)
{
    g_HasPseudoOverride[client] = false;
}

public void OnClientDisconnect(int client)
{
	g_HasPseudoOverride[client] = false;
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
	ClientCommand(client, "snd_restart");
	TCR_OnClientPutInServer(client);
}

public void OnEntityCreated(int entity, const char[] classname)
{
	TCR_OnEntityCreated(entity, classname);
}
