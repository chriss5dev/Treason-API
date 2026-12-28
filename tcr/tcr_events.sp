void TCR_HookEvents()
{
	HookEvent("preround_start", E_TCR_PreRoundStart);
	HookEvent("round_start", E_TCR_RoundStartPre, EventHookMode_Pre);
	HookEvent("round_start", E_TCR_RoundStartPost, EventHookMode_Post);
	HookEvent("round_end", E_TCR_RoundEnd, EventHookMode_Pre);
	HookEvent("role_revealed", E_TCR_AllRoleRevealEvents, EventHookMode_Pre);
	HookEvent("first_body_found", E_TCR_AllRoleRevealEvents, EventHookMode_Pre);
	HookEvent("first_role_revealed", E_TCR_AllRoleRevealEvents, EventHookMode_Pre);
	HookEvent("ability_resuscitate_used", E_TCR_Resuscitate, EventHookMode_Post);
	HookEvent("ability_revive_used", E_TCR_Revive, EventHookMode_Post);
	HookEvent("last_innocent", E_TCR_LastInnocent, EventHookMode_Pre);
	HookEvent("player_class", E_TCR_PlayerChangeClass, EventHookMode_Post);
	HookEvent("player_death", E_TCR_PlayerDeath, EventHookMode_Post);
	HookEvent("clues_spawn", E_TCR_CluesSpawn);
	//HookEvent("ability_resus_detective_used", E_TCR_ResuscitateDetective);
	//HookEvent("ability_resuscitate_used", E_TCR_Resuscitate);
}

//EVENTS
void E_TCR_PreRoundStart(Event event, const char[] name, bool dontBroadcast)
{
	if(g_forceWinActive)
	{
		//in the case this is accidentally true, set to false
		g_forceWinActive = false;
		g_cvDataForceWinActive.SetInt(0);
	}
	//reset global bool for whether last_innocent has already happened in the round
	g_lastInnocentTriggeredThisRound = false;
	//unassign all the customroles from clients
	ClearClientCustomRoles();
	//wipe all the registered roles
	ClearCustomRoles();
	//tell all the customrole plugins to register their roles
	if(g_cvDebug.BoolValue)
		PrintToServer("[TCR] Debug - Calling Global Forward \"OnRegisterCustomRoles()\"...");
	Call_StartForward(g_RegisterCustomRolesForward);
	Call_Finish();
}

void E_TCR_RoundStartPre(Event event, const char[] name, bool dontBroadcast)
{
	bool isCarnage = event.GetBool("iscarnage");
	if(!isCarnage)
	{
		g_bDisableEndRoundDetour = false;
		for(int i = 1;i <= MaxClients; i++)
		{
			if(!IsClientInGame(i)) {continue;}
			
			g_ClientClasses[i] = GetEntProp(i, Prop_Send, "m_iClass");
		}
	}
}

void E_TCR_RoundStartPost(Event event, const char[] name, bool dontBroadcast)
{
	TempDisableRatingPunishments();
	//ResetAllKarma();
	InitKillArrays();
	
	bool isCarnage = event.GetBool("iscarnage");
	if(!isCarnage)
	{
		AssignCustomRoles();
		
		if(g_HudTimer == INVALID_HANDLE)
		{
			g_HudTimer = CreateTimer(2.0, Timer_HudCustomRoles, _, TIMER_REPEAT);
		}
	}
}

Action E_TCR_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
	if(g_HudTimer != INVALID_HANDLE)
	{
		KillTimer(g_HudTimer);
		g_HudTimer = INVALID_HANDLE;
	}
	
	if(g_forceWinActive)
	{
		//reset it so we don't accidentally do this again
		g_forceWinActive = false;
		g_cvDataForceWinActive.SetInt(0);
		if(endConditionOverride != -1)
		{
			SetEventInt(event, "reason", endConditionOverride);
			endConditionOverride = -1;
		}
		if(potrOverride != -1)
		{
			int userid = GetClientUserId(potrOverride);
			SetEventInt(event, "potr_userid", userid);
			potrOverride = -1;
		}
		if(winnerOverride != -1)
		{
			SetEventInt(event, "winner", winnerOverride);
			winnerOverride = -1;
		}
		ClearClientCustomRoles();
		ClearCustomRoles();
		//ResetAllKarma();
		OverrideAllKillCounts();
		return Plugin_Changed;
	}
	ClearClientCustomRoles();
	ClearCustomRoles();
	//ResetAllKarma();
	OverrideAllKillCounts();
	return Plugin_Continue;
}

Action E_TCR_AllRoleRevealEvents(Event event, const char[] name, bool dontBroadcast)
{
	int clientid = event.GetInt("userid");
	int client = GetClientOfUserId(clientid);
	if(IsClientSoloCustomRole(client))
	{
		event.SetInt("role", 5);
		return Plugin_Changed;
	}
	return Plugin_Continue;
}

Action E_TCR_LastInnocent(Event event, const char[] name, bool dontBroadcast)
{
	if(g_lastInnocentTriggeredThisRound)
	{return Plugin_Handled;}

	int soloLastAlive = IsSurvivorSoloLastAlive();
	if (soloLastAlive != 0)
	{
		SoloWin(soloLastAlive);
		return Plugin_Handled;
	}
	
	bool innocentAlive = false;
	for(int i = 1;i <= MaxClients; i++)
	{
		if(!IsClientInGame(i)) {continue;}
		
		any role = GetClientRole(i);
		// find if there is an alive innocent type
		// (because solo is technically an innocent ID and the handler calling the event doesnt know that, so we have to cancel it if its wrong)
		if(role == TR_Innocent || role == TR_Detective || role == TR_Doctor)
		{
			innocentAlive = true;
			break;
		}
	}
	
	if(!innocentAlive)
	{return Plugin_Handled;}
	
	g_lastInnocentTriggeredThisRound = true;
	return Plugin_Continue;
}

void E_TCR_Resuscitate(Event event, const char[] name, bool dontBroadcast)
{
	for(int i = 1;i <= MaxClients; i++)
	{
		if(!IsClientInGame(i) || GetClientRole(i) == TR_None || GetClientRole(i) == TR_Ghost || IsClientZombie(i)) {continue;}
		
		int roleIndex = GetClientCustomRoleIndex(i);
		if(!IsCustomRoleValid(roleIndex)) {continue;}
		
		// find temp disabled custom role clients (non-zombie)
		if(g_TempDisabledClients[i])
		{
			//re-enable them
			g_TempDisabledClients[i] = false;
			InitClientCustomRole(i);
		}
	}
}

void E_TCR_Revive(Event event, const char[] name, bool dontBroadcast)
{
	//unused
}

void E_TCR_PlayerChangeClass(Event event, const char[] name, bool dontBroadcast)
{
	int client = GetClientOfUserId(event.GetInt("userid"));
	int newClass = event.GetInt("class");
	
	if(!IsClientInGame(client)) {return;}
	
	g_ClientClasses[client] = newClass;
}

void E_TCR_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
	int userid = event.GetInt("userid");
	int user = GetClientOfUserId(userid);
	if(user < 1 || user > MaxClients) // valid dying user
		return;
	HandleClientRagdoll(user);
	
	int attackerId = event.GetInt("attacker");
	int attacker = GetClientOfUserId(attackerId);
	if(attacker < 1 || attacker > MaxClients || attacker == user) // suicide
		return;
	if(!IsFakeClient(user))
		CreateTimer(0.1, Timer_HandleClientKilled, userid);
}

void E_TCR_CluesSpawn(Event event, const char[] name, bool dontBroadcast)
{
	InitAllCustomRoleAbilitiesAndGadgets();
}