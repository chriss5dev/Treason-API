#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>

// note that N_RegisterCustomRole belongs to treason_customroles.sp for convenience.

void CreateNatives()
{
	//tapi
	CreateNative("TAPI_Version", N_TAPI_Version);
	//client data
	CreateNative("GetClientScoreboardKarma", N_GetClientScoreboardKarma);
	CreateNative("GetClientKarma", N_GetClientKarma);
	CreateNative("SetClientKarma", N_SetClientKarma);
	CreateNative("IsClientZombie", N_IsClientZombie);
	CreateNative("SetClientZombie", N_SetClientZombie);
	CreateNative("IsClientRevealed", N_IsClientRevealed);
	CreateNative("SetClientRevealed", N_SetClientRevealed);
	CreateNative("GetClientPseudoName", N_GetClientPseudoName);
	CreateNative("OverrideClientPseudoName", N_OverrideClientPseudoName);
	CreateNative("RestoreClientPseudoName", N_RestoreClientPseudoName);
	CreateNative("GetClientState", N_GetClientState);
	//roles
	CreateNative("GetClientRoleID", N_GetClientRoleID);
	CreateNative("SetClientRoleID", N_SetClientRoleID);
	CreateNative("GetClientRole", N_GetClientRole);
	CreateNative("SetClientRole", N_SetClientRole);
	CreateNative("GetClientRoleUnfiltered", N_GetClientRoleUnfiltered);
	CreateNative("GetClientRoleNameVanilla", N_GetClientRoleNameVanilla);
	CreateNative("GetClientRoleIDName", N_GetClientRoleIDName);
	//special innocents
	CreateNative("GetDetectiveIndex", N_GetDetectiveIndex);
	CreateNative("GetDoctorIndex", N_GetDoctorIndex);
	//class
	CreateNative("GetClientClass", N_GetClientClass);
	//abilities
	CreateNative("GetClientAbility", N_GetClientAbility);
	CreateNative("GetClientAbilities", N_GetClientAbilities);
	CreateNative("AddClientAbility", N_AddClientAbility);
	CreateNative("ResetClientAbilities", N_ResetClientAbilities);
	//gadgets
	CreateNative("GetClientGadget", N_GetClientGadget);
	CreateNative("GetClientGadgets", N_GetClientGadgets);
	CreateNative("AddClientGadget", N_AddClientGadget);
	CreateNative("ResetClientGadgets", N_ResetClientGadgets);
	//round data
	CreateNative("GetIsCarnage", N_GetIsCarnage);
	CreateNative("ForceEndRound", N_ForceEndRound);
}

bool ShouldRejectNative(Handle plugin)
{
	if(g_IsWindowsServer)
	{
		char pluginName[64];
		if(GetPluginInfo(plugin, PlInfo_Name, pluginName, 64))
			PrintToServer("[TAPI] Plugin '%s' attempted to call a Linux-only native! Does this plugin support Windows?", pluginName);
		return true;
	}
	return false;
}

int N_TAPI_Version(Handle plugin, int numParams)
{
	return view_as<int>(TAPI_VERSION_INT);
}

int N_GetClientScoreboardKarma(Handle plugin, int numParams)
{
	// PRE must exist
	if(g_PlayerResourceEntity == -1) {return -1;}

	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	// Read from netprop
	int karma = GetEntProp(g_PlayerResourceEntity, Prop_Send, "m_iKarma", 4, client);

	return karma;
}

int N_GetClientKarma(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	if(IsClientInGame(client))
	{
		//check server memory
		return GetEntData(client, g_KarmaOffset, 1);
	}
	return -1;
}

any N_SetClientKarma(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get karma (parameter 2)
	int karma = GetNativeCell(2);

	if(IsClientInGame(client))
	{
		SetEntData(client, g_KarmaOffset, karma);
		return true;
	}
	return false;
}

int N_IsClientZombie(Handle plugin, int numParams)
{
	// PRE must exist
	if(g_PlayerResourceEntity == -1) {return -1;}

	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	// Read from netprop
	int isZombie = GetEntProp(g_PlayerResourceEntity, Prop_Send, "m_bIsZombie", 1, client);

	return isZombie;
}

any N_SetClientZombie(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get state (parameter 2)
	int state = GetNativeCell(2);
	// Get modelUpdate (parameter 3)
	int role = GetNativeCell(3);

	if(!IsClientInGame(client))
	{return false;}

	if(state == 1)
	{
		SetEntData(client, g_ZombieOffset, state);

		if(role == 2)
		{
			SetClientRole(client, TR_Traitor);
		}
		else if(role == 1)
		{
			SetClientRole(client, TR_Innocent);
		}
		else
		{
			switch(GetClientRole(client))
			{
				case TR_Innocent, TR_Detective, TR_Doctor:
				{
					SetClientRole(client, TR_Innocent);
				}
				case TR_Traitor:
				{
					SetClientRole(client, TR_Traitor);
				}
			}
		}
		return true;
	}
	else if(state == 0)
	{
		SetEntData(client, g_ZombieOffset, state);
		return true;
	}
	return false;
}

int N_GetClientPseudoName(Handle plugin, int numParams)
{
	// PRE must exist
	if(g_PlayerResourceEntity == -1) {return -1;}

	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	// Read from netprop
	int name = GetEntProp(g_PlayerResourceEntity, Prop_Send, "m_iPseudoName", 4, client);

	return name;
}

void N_OverrideClientPseudoName(Handle plugin, int numParams) // Linux-only
{
	if(ShouldRejectNative(plugin))
		return;
		
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	int name = GetNativeCell(2);

	g_PseudoOverride[client] = name;
    g_HasPseudoOverride[client] = true;
}

void N_RestoreClientPseudoName(Handle plugin, int numParams) // Linux-only
{
	if(ShouldRejectNative(plugin))
		return;
		
	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	g_HasPseudoOverride[client] = false;
    g_PseudoOverride[client] = 0;
}

any N_GetClientState(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	if(client > 0 && IsClientInGame(client))
	{return GetEntProp(client, Prop_Send, "m_iPlayerState");}
	return -1;
}

any N_GetClientRoleID(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	if(client <= MaxClients && IsClientInGame(client))
	{
		//check server memory
		return GetEntData(client, g_RoleOffset, 1);
	}
	return -1;
}

any N_SetClientRoleID(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get role index (parameter 2)
	int role = GetNativeCell(2);

	if(role <= 5 && role >= 0 && IsClientInGame(client))
	{
		SetEntData(client, g_RoleOffset, role);
		return true;
	}
	return false;
}

any N_GetClientRole(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	if(IsClientInGame(client))
	{
		any playerState = GetClientState(client);
		if(playerState == TS_Ghost)
		{return TR_Ghost;}
		else if(playerState == TS_Spectator || (playerState != TS_Default && playerState != TS_Injured))
		{return TR_None;}
		else if(IsClientSoloCustomRole(client) && (playerState == TS_Default || playerState == TS_Injured))
		{return TR_Solo;}
		else
		{
			//otherwise we good to check server memory
			int role = GetEntData(client, g_RoleOffset, 1);
			return role;
		}
	}
	return TA_None;
}

any N_SetClientRole(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get role (parameter 2)
	int role = GetNativeCell(2);

	if(role <= 5 && role >= 0 && IsClientInGame(client))
	{
		SetEntData(client, g_RoleOffset, role);
		SDKCall(g_hUpdatePlayerAppearance, client, role, true);
		if(role == 5) SetEntityModel(client, "models/player/mafia_don.mdl");
		return true;
	}
	return false;
}

any N_GetClientRoleUnfiltered(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	if(IsClientInGame(client))
	{
		if(IsClientSoloCustomRole(client))
		{return TR_Solo;}
		else
		{
			//otherwise we good to check server memory
			int role = GetEntData(client, g_RoleOffset, 1);
			return role;
		}
	}
	return TA_None;
}

any N_IsClientRevealed(Handle plugin, int numParams)
{
	// PRE must exist
	if(g_PlayerResourceEntity == -1) {return -1;}

	// Get client index (parameter 1)
	int client = GetNativeCell(1);

	// Read from netprop
	int revealed = GetEntProp(g_PlayerResourceEntity, Prop_Send, "m_bRevealed", 1, client);

	return revealed;
}

any N_SetClientRevealed(Handle plugin, int numParams)
{
	// PRE must exist
	if(g_PlayerResourceEntity == -1) {return false;}

	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get desired revealed state (parameter 2)
	int revealed = GetNativeCell(2);

	// Set netprop
	SetEntProp(g_PlayerResourceEntity, Prop_Send, "m_bRevealed", revealed, 1, client);

	return true;
}

any N_GetClientRoleIDName(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	char name[32];
	int size = GetNativeCell(3);
	if(IsClientInGame(client))
	{
		int role = GetClientRoleID(client);
			switch (role)
			{
				case TR_None: name = "Unassigned";
				case TR_Innocent: name = "Innocent";
				case TR_Traitor: name = "Traitor";
				case TR_Detective: name = "Detective";
				case TR_Doctor: name = "Doctor";
				case TR_Annihilator: name = "Annihilator";
				default: return false;
			}

		SetNativeString(2, name, size);
		return true;
	}
	return false;
}

any N_GetClientRoleNameVanilla(Handle plugin, int numParams)
{
	int client = GetNativeCell(1);
	char name[32];
	int size = GetNativeCell(3);
	if(IsClientInGame(client))
	{
		int role = GetClientRole(client);
		switch (role)
		{
			case TR_None: name = "Unassigned";
			case TR_Innocent: name = "Innocent";
			case TR_Traitor: name = "Traitor";
			case TR_Detective: name = "Detective";
			case TR_Doctor: name = "Doctor";
			case TR_Annihilator: name = "Annihilator";
			case TR_Ghost: name = "Ghost";
			case TR_Solo: name = "Innocent";
			default: name = "INVALID_ROLE";
		}
		SetNativeString(2, name, size);
		return true;
	}
	return false;
}

int N_GetDetectiveIndex(Handle plugin, int numParams)
{
	if(g_DetectiveIndex > 0 && IsPlayerAlive(g_DetectiveIndex))
	{
		return g_DetectiveIndex;
	}
	else
	{
		//foreach(int i in clientIndex[]) sim
		for (int i = 1; i <= MaxClients; i++)
		{
			if (IsClientInGame(i) && GetClientRole(i) == TR_Detective)
			{
				return i;
			}
		}
	}
	return 0;
}

int N_GetDoctorIndex(Handle plugin, int numParams)
{
	if(g_DoctorIndex > 0 && IsPlayerAlive(g_DoctorIndex))
	{
		return g_DoctorIndex;
	}
	else
	{
		//foreach(int i in clientIndex[]) sim
		for (int i = 1; i <= MaxClients; i++)
		{
			if (IsClientInGame(i) && GetClientRole(i) == TR_Doctor)
			{
				return i;
			}
		}
	}
	return 0;
}

any N_GetClientClass(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	if(IsClientInGame(client))
	{
		return GetEntProp(client, Prop_Send, "m_iClass");
	}
	return TClass_Invalid;
}

any N_GetClientAbility(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get ability slot (parameter 2)
	int slot = GetNativeCell(2);

	if(IsClientInGame(client) && slot < 3)
	{
		int ability = GetEntProp(client, Prop_Send, "m_nAbilities", 1, slot);
		return ability;
	}
	return TA_None;
}

any N_GetClientAbilities(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	int abilities[3];
	int size = GetNativeCell(3);
	if(IsClientInGame(client))
	{
		abilities[0] = GetEntProp(client, Prop_Send, "m_nAbilities", 1, 0);
		abilities[1] = GetEntProp(client, Prop_Send, "m_nAbilities", 1, 1);
		abilities[2] = GetEntProp(client, Prop_Send, "m_nAbilities", 1, 2);
		SetNativeArray(2, abilities, size);
		return true;
	}
	return false;
}

any N_ResetClientAbilities(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	if(IsClientInGame(client))
	{
		SDKCall(g_hRemoveAllAbilities, client);
		return true;
	}
	return false;
}

any N_AddClientAbility(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	int ability = GetNativeCell(2);
	if(IsClientInGame(client))
	{
		SDKCall(g_hAddAbility, client, ability);
		return true;
	}
	return false;
}

any N_GetClientGadget(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	// Get gadget slot (parameter 2)
	int slot = GetNativeCell(2);

	if(IsClientInGame(client) && slot < 2)
	{
		int gadget = GetEntProp(client, Prop_Send, "m_nGadgets", 1, slot);
		return gadget;
	}
	return TG_None;
}

any N_GetClientGadgets(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	int gadgets[2];
	int size = GetNativeCell(3);
	if(IsClientInGame(client))
	{
		gadgets[0] = GetEntProp(client, Prop_Send, "m_nGadgets", 1, 0);
		gadgets[1] = GetEntProp(client, Prop_Send, "m_nGadgets", 1, 1);
		SetNativeArray(2, gadgets, size);
		return true;
	}
	return false;
}

any N_ResetClientGadgets(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	if(IsClientInGame(client))
	{
		SDKCall(g_hRemoveAllGadgets, client);
		return true;
	}
	return false;
}

any N_AddClientGadget(Handle plugin, int numParams)
{
	// Get client index (parameter 1)
	int client = GetNativeCell(1);
	int gadget = GetNativeCell(2);
	if(IsClientInGame(client))
	{
		SDKCall(g_hAddGadget, client, gadget);
		return true;
	}
	return false;
}

any N_GetIsCarnage(Handle plugin, int numParams)
{
	// Get "includePreRound" (parameter 1)
	bool includePreRound = GetNativeCell(1);

	if(includePreRound)
	{return g_IsCarnagePreRound;}
	else
	{return g_IsCarnage;}
}

//g_hEndRoundCall
any N_ForceEndRound(Handle plugin, int numParams)
{
	if(numParams < 2) {return false;}
	any endCondition = GetNativeCell(1);
	int winner = GetNativeCell(2);
	if(endCondition > 0 && endCondition <= 4)
	{
		g_bDisableEndRoundDetour = true;
		switch(endCondition)
		{
			case TE_TeamWin:
			{
				if(winner != 1 && winner != 2) {
					PrintToServer("[TCR] Error - ForceEndRound provided winning team \"%d\" is invalid.", winner);
					return false;
				}
				SDKCall(g_hEndRoundCall, winner, endCondition, true, false, false, false);
			}
			case TE_Deathmatch:
			{
				if(g_cvEnableDeathmatchMusic != null && g_cvEnableDeathmatchMusic.IntValue == 0)
				{
					//validate winner client
					if(winner <= 0 || winner > MaxClients || !IsClientInGame(winner)) {
						PrintToServer("[TCR] Error - ForceEndRound provided deathmatch winner client \"%d\" is invalid.", winner);
						return false;
					}
					//set endCondition to None/Invalid
					endConditionOverride = 0;
					//potr is winner client
					potrOverride = winner;
					//set winnerOverride to invalid team 4
					winnerOverride = 4;
					//CTreasonGameRules::SetWinningTeam
					SDKCall(g_hEndRoundCall, winnerOverride, endConditionOverride, true, false, false, false);
					//send annihilation message
					PrintToChatAll("\x07FF7700%N\x07FFFFFF has survived the carnage round!", winner);
				}
				else
				{
					//validate winner client
					if(winner <= 0 || winner > MaxClients || !IsClientInGame(winner)) {
						PrintToServer("[TCR] Error - ForceEndRound provided deathmatch winner client \"%d\" is invalid.", winner);
						return false;
					}
					//set endCondition to Deathmatch
					endConditionOverride = 2;
					//set winnerOverride to provided winner
					winnerOverride = winner;
					//CTreasonGameRules::SetWinningTeam
					SDKCall(g_hEndRoundCall, winnerOverride, endConditionOverride, true, false, false, false);
				}
			}
			case TE_Time:
			{
				//validate winner team
				if(winner < 0 || winner > 2) {
					PrintToServer("[TCR] Error - ForceEndRound provided winning-by-time team \"%d\" is invalid.", winner);
					return false;
				}
				//set endCondition to Time
				endConditionOverride = 3;
				//CTreasonGameRules::SetWinningTeam
				SDKCall(g_hEndRoundCall, winner, endConditionOverride, true, false, false, false);
			}
			case TE_Solo:
			{
				if(winner <= 0 || winner > MaxClients || !IsClientInGame(winner)) {
					PrintToServer("[TCR] Error - ForceEndRound provided solo winner client \"%d\" is invalid.", winner);
					return false;
				}
				//set endCondition to None/Invalid
				endConditionOverride = 0;
				//potr is winner client
				potrOverride = winner;
				//CTreasonGameRules::SetWinningTeam
				SDKCall(g_hEndRoundCall, 0, endConditionOverride, true, false, false, false);
				//customrole plugins are responsible for creating their own win text and notifications
			}
		}
		if(g_forceWinActive)
		{
			g_cvDataForceWinActive.SetInt(1);
			
			if(g_cvDebug.BoolValue)
				PrintToServer("[TCR] Debug - ForceEndRound called with endCondition \"%d\" and winner \"%d\".", endCondition, winner);
		}
		return true;
	}
	PrintToServer("[TCR] Error - ForceEndRound provided endCondition \"%d\" is invalid.", endCondition);
	return false;
}