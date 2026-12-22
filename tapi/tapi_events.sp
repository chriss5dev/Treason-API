void HookEvents()
{
	HookEvent("round_start", E_RoundStart);
	HookEvent("round_end", E_RoundEnd, EventHookMode_Pre);
	HookEvent("preround_start", E_PreRoundStart);
	HookEvent("player_death", E_PlayerDeath);
	HookEvent("ability_resus_detective_used", E_ResuscitateDetective);
	HookEvent("ability_resuscitate_used", E_Resuscitate);
	
	//TCR
	TCR_HookEvents();
}

// EVENTS
void E_RoundStart(Event event, const char[] name, bool dontBroadcast)
{
	g_DetectiveIndex = event.GetInt("detectiveindex");
	g_DoctorIndex = event.GetInt("doctorindex");
	g_IsCarnage = event.GetBool("iscarnage");
}

Action E_RoundEnd(Event event, const char[] name, bool dontBroadcast)
{
	// g_forceWinActive is now included and updated from treason_customroles since 1.4.0 "conglomorate" branch
	/*int g_forceWinActive = 0;
	if(g_cvDatag_forceWinActive != null)
	{g_forceWinActive = g_cvDataForceWinActive.IntValue;}*/
	int enableDeathmatchMusic = g_cvEnableDeathmatchMusic.IntValue;
	
	// if g_forceWinActive is false && its a deathmatch round end && deathmatch music disabled
	if(!g_forceWinActive && event.GetInt("reason") == 2 && enableDeathmatchMusic == 0)
	{
		int winner = event.GetInt("winner");
		
		if(winner > 0 && IsClientInGame(winner))
		{
			// simulate the normal chat text on deathmatch
			PrintToChatAll("\x07FF7700%N\x07FFFFFF has survived the carnage round!", winner);
			// Winner will be the POTR for a deathmatch round end
			SetEventInt(event, "potr_userid", GetClientUserId(winner));
		}
		// reason NONE
		SetEventInt(event, "reason", 0);
		// set winner to an invalid team (REDACTED wins)
		SetEventInt(event, "winner", 4);
		return Plugin_Changed;
	}
	return Plugin_Continue;
}

void E_PreRoundStart(Event event, const char[] name, bool dontBroadcast)
{
	g_DetectiveIndex = 0;
	g_DoctorIndex = 0;
	g_IsCarnagePreRound = event.GetBool("iscarnage");
	g_IsCarnage = false;
}

void E_PlayerDeath(Event event, const char[] name, bool dontBroadcast)
{
	int userid = event.GetInt("userid");
	int user = GetClientOfUserId(userid);
	
	if(user == g_DetectiveIndex)
	{g_DetectiveIndex = 0;}
	if(user == g_DoctorIndex)
	{g_DoctorIndex = 0;}
}

void E_Resuscitate(Event event, const char[] name, bool dontBroadcast)
{
	//foreach(int i in clientIndex[]) sim
	for (int i = 1; i <= MaxClients; i++)
	{	
		if (IsClientInGame(i) && GetClientRole(i) == TR_Detective)
		{
			g_DetectiveIndex = i;
		}
	}
}

void E_ResuscitateDetective(Event event, const char[] name, bool dontBroadcast)
{
	//foreach(int i in clientIndex[]) sim
	for (int i = 1; i <= MaxClients; i++)
	{	
		if (IsClientInGame(i) && GetClientRole(i) == TR_Doctor)
		{
			g_DoctorIndex = i;
		}
	}
}

