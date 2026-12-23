#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>

void RegisterCommands()
{
	RegConsoleCmd("tapi", Cmd_TAPI);
	RegConsoleCmd("tapi_int", Cmd_TAPI_INT);
	
	RegAdminCmd("tapi_getability", Cmd_GetAbility, ADMFLAG_ROOT);
	RegAdminCmd("tapi_getgadget", Cmd_GetGadget, ADMFLAG_ROOT);
	RegAdminCmd("tapi_getroleid", Cmd_GetRoleID, ADMFLAG_ROOT);
	RegAdminCmd("tapi_getrole", Cmd_GetRole, ADMFLAG_ROOT);
	RegAdminCmd("tapi_getzombie", Cmd_GetZombie, ADMFLAG_ROOT);
	RegAdminCmd("tapi_setzombie", Cmd_SetZombie, ADMFLAG_ROOT);
	RegAdminCmd("tapi_getkarma", Cmd_GetKarma, ADMFLAG_ROOT);
	RegAdminCmd("tapi_setkarma", Cmd_SetKarma, ADMFLAG_ROOT);
	RegAdminCmd("tapi_listclients", Cmd_ListClients, ADMFLAG_ROOT);
	RegAdminCmd("tapi_testoffsets", Cmd_TestOffsets, ADMFLAG_ROOT);
	RegAdminCmd("tapi_platform", Cmd_Platform, ADMFLAG_ROOT);
	
	TCR_RegisterCommands();
}

Action Cmd_TAPI(int client, int args)
{
	PrintToConsole(client, "[TAPI] Server is running TAPI version %s", TAPI_VERSION);
	return Plugin_Handled;
}

Action Cmd_TAPI_INT(int client, int args)
{
	PrintToConsole(client, "[TAPI] Server is running TAPI version %d", TAPI_VERSION_INT);
	return Plugin_Handled;
}

Action Cmd_GetAbility(int client, int args)
{
	if(args != 1) {
		PrintToConsole(client, "usage: tapi_getability <slot> (slots start from 0)");
		return Plugin_Handled;
	}
	
	int slot = GetCmdArgInt(1);
	int ability = GetClientAbility(client, slot);
	
	if(slot>2)
		PrintToConsole(client, "Client has ability %d in slot %d. This slot ID may be invalid.", ability, slot);
	else if(ability < 0 || ability > 16)
		PrintToConsole(client, "Client has ability %d in slot %d. This ability ID may be invalid.", ability, slot);
	else
		PrintToConsole(client, "Client has ability %d in slot %d.", ability, slot);
	return Plugin_Handled;
}

Action Cmd_GetGadget(int client, int args)
{
	if(args != 1) {
		PrintToConsole(client, "usage: tapi_getgadget <slot> (slots start from 0)");
		return Plugin_Handled;
	}
	int slot = GetCmdArgInt(1);
	int gadget = GetClientGadget(client, slot);
	
	if(slot>1)
		PrintToConsole(client, "Client has gadget %d in slot %d. This slot ID may be invalid.", gadget, slot);
	else if(gadget < 0 || gadget > 20)
		PrintToConsole(client, "Client has gadget %d in slot %d. This gadget ID may be invalid.", gadget, slot);
	else
		PrintToConsole(client, "Client has gadget %d in slot %d.", gadget, slot);
	return Plugin_Handled;
}

Action Cmd_GetRoleID(int client, int args)
{
	if(args != 0) {
		PrintToConsole(client, "usage: tapi_getroleid");
		return Plugin_Handled;
	}
	
	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int role = GetClientRoleID(client);
	if(role < 0 || role > 5)
		PrintToConsole(client, "Client has role ID %d. This role ID is invalid.", role);
	else
		PrintToConsole(client, "Client has role ID %d.", role);
	return Plugin_Handled;
}

Action Cmd_GetRole(int client, int args)
{
	if(args != 0) {
		PrintToConsole(client, "usage: tapi_getrole");
		return Plugin_Handled;
	}

	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int role = GetClientRole(client);
	if(role < 0 || role > 7)
		PrintToConsole(client, "Client has role %d. This role is invalid.", role);
	else
		PrintToConsole(client, "Client has role %d.", role);
	return Plugin_Handled;
}

Action Cmd_GetZombie(int client, int args)
{
	if(args != 0) {
		PrintToConsole(client, "usage: tapi_getzombie");
		return Plugin_Handled;
	}
	
	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int state = IsClientZombie(client);
	PrintToConsole(client, "Client has zombie state %d.", state);
	return Plugin_Handled;
}

Action Cmd_SetZombie(int client, int args)
{
	if(args < 1) {
		PrintToConsole(client, "usage: tapi_setzombie <state> <optionalRole>");
		return Plugin_Handled;
	}
	
	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int role = 0;
	if(args == 2)
		role = GetCmdArgInt(2);
	
	int state = GetCmdArgInt(1);
	SetClientZombie(client, state, role);
	PrintToConsole(client, "Client zombie state set to %d.", state);
	return Plugin_Handled;
}

Action Cmd_GetKarma(int client, int args)
{
	if(args != 0) {
		PrintToConsole(client, "usage: tapi_getkarma");
		return Plugin_Handled;
	}
	
	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int karma = GetClientKarma(client);
	PrintToConsole(client, "Client has %d karma.", karma);
	return Plugin_Handled;
}

Action Cmd_SetKarma(int client, int args)
{
	if(args != 1) {
		PrintToConsole(client, "usage: tapi_setkarma <karma>");
		return Plugin_Handled;
	}
	
	if(client == 0 || !IsClientInGame(client)) {
		PrintToConsole(client, "This command can only be called by clients.");
		return Plugin_Handled;
	}
	
	int karma = GetCmdArgInt(1);
	SetEntData(client, g_KarmaOffset, karma);
	PrintToConsole(client, "Client karma set to %d.", karma);
	return Plugin_Handled;
}

Action Cmd_ListClients(int client, int args)
{
	for(int i = 1; i <= MaxClients; i++)
	{
		PrintToConsole(client, "Client %d:", i);
		PrintToConsole(client, "- IsFakeClient = %d", IsFakeClient(i));
		
		if(!IsClientConnected(i)) {
			PrintToConsole(client, "- IsClientConnected = 0");
			continue;
		}
		PrintToConsole(client, "- IsClientConnected = 1");
		PrintToConsole(client, "----- UserID = %d", GetClientUserId(i));
		PrintToConsole(client, "----- Address = 0x%X", GetEntityAddress(i));
		
		if(!IsClientInGame(i)) {
			PrintToConsole(client, "- IsClientInGame = 0");
			continue;
		}
		PrintToConsole(client, "- IsClientInGame = 1");
		PrintToConsole(client, "----- Karma = %d", GetClientKarma(i));
		PrintToConsole(client, "----- Role = %d", GetClientRole(i));
		PrintToConsole(client, "----- IsZombie = %d", IsClientZombie(i));
	}
	return Plugin_Handled;
}

Action Cmd_TestOffsets(int client, int args)
{
	if(args != 1)
		PrintToConsole(client, "usage: tapi_testoffsets <displayResultsInChat?>");
	
	int role = GetEntData(client, g_RoleOffset, 4);
	int zombie = GetEntData(client, g_ZombieOffset, 1);
	int karma = GetEntData(client, g_KarmaOffset, 4);
	int correctKills = GetEntData(client, g_CorrectKillsOffset, 4);
	int incorrectKills = GetEntData(client, g_IncorrectKillsOffset, 4);
	int kills = GetEntData(client, g_KillCountOffset, 4);
	
	if(GetCmdArgInt(1) == 1) {
		PrintToChat(client, "RoleID [0x%X] = %d", g_RoleOffset, role);
		PrintToChat(client, "Zombie [0x%X] = %d", g_ZombieOffset, zombie);
		PrintToChat(client, "Karma  [0x%X] = %d", g_KarmaOffset, karma);
		PrintToChat(client, "CorrectKills   [0x%X] = %d", g_CorrectKillsOffset, correctKills);
		PrintToChat(client, "IncorrectKills [0x%X] = %d", g_IncorrectKillsOffset, incorrectKills);
		PrintToChat(client, "Kills  [0x%X] = %d", g_KillCountOffset, kills);
		return Plugin_Handled;
	}
	
	PrintToConsole(client, "RoleID [0x%X] = %d", g_RoleOffset, role);
	PrintToConsole(client, "Zombie [0x%X] = %d", g_ZombieOffset, zombie);
	PrintToConsole(client, "Karma  [0x%X] = %d", g_KarmaOffset, karma);
	PrintToConsole(client, "CorrectKills   [0x%X] = %d", g_CorrectKillsOffset, correctKills);
	PrintToConsole(client, "IncorrectKills [0x%X] = %d", g_IncorrectKillsOffset, incorrectKills);
	PrintToConsole(client, "Kills  [0x%X] = %d", g_KillCountOffset, kills);
	return Plugin_Handled;
}

Action Cmd_Platform(int client, int args)
{
	if(g_IsWindowsServer) {
		PrintToConsole(client, "Server is running on Windows.");
		return Plugin_Handled;
	}
	PrintToConsole(client, "Server is running on Linux.");
	return Plugin_Handled;
}