void TCR_RegisterCommands()
{
	RegConsoleCmd("tapi_action1", CmdAction1);

	//temp
	RegAdminCmd("sm_getcr", CmdGetCustomRole, ADMFLAG_ROOT);
	RegAdminCmd("sm_setcr", CmdSetCustomRole, ADMFLAG_ROOT);
	RegAdminCmd("tapi_listcr", CmdListCustomRoles, ADMFLAG_ROOT);
	RegAdminCmd("sm_listcr", CmdListCustomRoles, ADMFLAG_ROOT);
	RegAdminCmd("tapi_endround", CmdEndRound, ADMFLAG_ROOT);
	RegAdminCmd("sm_endround", CmdEndRound, ADMFLAG_ROOT);
	
	RegAdminCmd("tcr_get", CmdGetCustomRole, ADMFLAG_ROOT);
	RegAdminCmd("tcr_set", CmdSetCustomRole, ADMFLAG_ROOT);
	RegAdminCmd("tcr_list", CmdListCustomRoles, ADMFLAG_ROOT);
}

//COMMANDS
Action CmdAction1(int client, int args)
{
	//add extra tapi_action1 logic necessary for api usage.
	//as of right now, thats nothing.
	//usage of action1: RegConsoleCmd("tapi_action1", DesiredFunctionNameHere);
	return Plugin_Handled;
}

Action CmdGetCustomRole(int client, int args)
{
	int roleIndex = GetClientCustomRoleIndex(client);
	PrintToChat(client, "CustomRoleIndex: %d", roleIndex);
	return Plugin_Handled;
}

Action CmdSetCustomRole(int client, int args)
{
	int roleIndex = GetCmdArgInt(1);
	g_ClientRoles[client] = roleIndex;
	PrintToChat(client, "CustomRoleIndex: %d", roleIndex);
	return Plugin_Handled;
}

Action CmdListCustomRoles(int client, int args)
{
	for(int i = 0;i < MAXCUSTOMROLES; i++)
	{
		if(g_CustomRoles[i].id[0] != '\0')
		{
			char id[32];
			char displayName[32];
			strcopy(id, sizeof(id), g_CustomRoles[i].id);
			strcopy(displayName, sizeof(displayName), g_CustomRoles[i].displayName);
			PrintToConsole(client, "### %s ###", displayName);
			PrintToConsole(client, "Index: %d", i);
			PrintToConsole(client, "ID: %s", id);
		}
	}
	return Plugin_Handled;
}

Action CmdEndRound(int client, int args)
{
	if(args == 2)
	{
			int winner = GetCmdArgInt(1);
			int endCondition = GetCmdArgInt(2);
			SDKCall(g_hEndRoundCall, winner, endCondition, true, false, false, false);
			PrintToConsole(client, "EndRound: (winner:%d, reason:%d, ...)", winner, endCondition);
			PrintToConsole(client, "SDKCall: CTreasonGameRules::SetWinningTeam(%d, %d, true, false, false, false)", winner, endCondition);
	}
	else
	{
		PrintToConsole(client, "usage: tapi_endround <winner> <endCondition>");
		PrintToConsole(client, "note: refer to treason.inc for a list of all valid values.");
	}
	return Plugin_Handled;
}
