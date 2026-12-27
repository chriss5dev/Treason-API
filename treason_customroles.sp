#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>
#include <dhooks>
#include <treason>
#include <chriss5math>
#include <sendproxy>
#define MAXCUSTOMROLES 16
#define PROTOTYPE_VERSION_LATEST 2

//sendproxy
bool g_bSendProxyAvailable = false;

//kills data storage
int g_CorrectKills[T_MAXPLAYERS];
int g_IncorrectKills[T_MAXPLAYERS];

CustomRole g_CustomRoles[MAXCUSTOMROLES];
int g_ClientRoles[T_MAXPLAYERS];
int g_ClientClasses[T_MAXPLAYERS];
bool g_TempDisabledClients[T_MAXPLAYERS];
bool g_RecentlySelectedSoloClients[T_MAXPLAYERS];
int g_CurrentlyDyingClient = -1;
int g_CurrentlyKillingClient = -1;
bool g_bDisableEndRoundDetour = false;
Handle g_HudTimer = INVALID_HANDLE;

int endConditionOverride = -1;
int potrOverride = -1;
int winnerOverride = -1;
bool g_forceWinActive = false;
bool g_lastInnocentTriggeredThisRound = false;

#include "tcr/tcr_convars.sp"
#include "tcr/tcr_forwards.sp"
#include "tcr/tcr_natives.sp"
#include "tcr/tcr_events.sp"
#include "tcr/tcr_cmds.sp"

// initialize and setup
void TCR_OnPluginStart()
{
	//confirm sendproxy is running on the server
    if (CanTestFeatures() && GetFeatureStatus(FeatureType_Native, "SendProxy_Hook") == FeatureStatus_Available)
    {
        g_bSendProxyAvailable = true;
        PrintToServer("[TCR] SendProxy extension detected!");
    }
    else
    {
        g_bSendProxyAvailable = false;
        SetFailState("[TCR] ERROR! SendProxy extension functions are missing from the server.");
        return;
    }
	
	TCR_CreateForwards();
	HookUserMessage(GetUserMessageId("SayText"), SayText, true);
	PrintToServer("[TCR] Treason Custom Roles Loaded!");
	
	ClearCustomRoles();
	
	//killcount stuff
	InitKillArrays();
}

Action OnTakeDamage(int victim, int &attacker, int &inflictor, float &damage, int &damagetype)
{
	//if dmg will kill them && victim is valid range
	if (victim > 0 && victim <= MaxClients && damage >= GetClientHealth(victim))
	{
		// track and validate client indexes
		if(attacker > 0 && attacker <= MaxClients)
		{
			g_CurrentlyDyingClient = victim;
			g_CurrentlyKillingClient = attacker;
			IncrementKillCount(attacker, victim);
			TryUpdateSoloClientKarma();
		}
	}
	
	return Plugin_Continue;
}

void TryUpdateSoloClientKarma()
{
	if(g_CurrentlyDyingClient == g_CurrentlyKillingClient)
		return;
	
	treasonRole killingRole = GetClientRole(g_CurrentlyKillingClient);
	if(killingRole != TR_Solo)
		return;
		
	treasonRole dyingRole = GetClientRole(g_CurrentlyDyingClient);
	if(dyingRole == TR_Doctor || dyingRole == TR_Detective)
		AddClientKarma(g_CurrentlyKillingClient, -g_cvKarmaKillConfirmedTeammate.IntValue);
	else AddClientKarma(g_CurrentlyKillingClient, -g_cvKarmaKillUnconfirmedTeammate.IntValue);
}


//used for overriding killed_by messages
Action SayText(UserMsg msg_id, Handle msg, const int[] players, int playersNum, bool reliable, bool init)
{
	int client = BfReadByte(msg);
	
	if(g_CurrentlyDyingClient == g_CurrentlyKillingClient || client <= 0)
		return Plugin_Continue;
	
	if(client == g_CurrentlyDyingClient)
	{
		char buffer[256];
		BfReadString(msg, buffer, sizeof(buffer));
		any role = GetClientRoleUnfiltered(client);
		any killingRole = GetClientRoleUnfiltered(g_CurrentlyKillingClient);
		
		if(role == TR_Detective || role == TR_Doctor)
			role = TR_Innocent;
		if(killingRole == TR_Detective || killingRole == TR_Doctor)
			killingRole = TR_Innocent;
		
		//CASES
		//solo recieves killed_byteammate (all roles are enemies)
		if(role == TR_Solo && StrEqual("#Treason_Killed_ByTeammate", buffer, true))
		{
			//replace message with enemy
			CreateSayTextDeferred(client, "#Treason_Killed_ByEnemy");
			return Plugin_Handled;
		}
		//innocent recieves killed_byteammate from solo (solo is not a teammate)
		if(role == TR_Innocent && killingRole == TR_Solo && StrEqual("#Treason_Killed_ByTeammate", buffer, true))
		{
			//replace message with enemy
			CreateSayTextDeferred(client, "#Treason_Killed_ByEnemy");
			return Plugin_Handled;
		}
		//innocent recieves killed_byinnocent from solo (solo is not an innocent)
		if(role == TR_Innocent && killingRole == TR_Solo && StrEqual("#Treason_Killed_ByInnocent", buffer, true))
		{
			//replace message with enemy
			CreateSayTextDeferred(client, "#Treason_Killed_ByEnemy");
			return Plugin_Handled;
		}
	}
	else if(client == g_CurrentlyKillingClient)
	{
		char buffer[256];
		BfReadString(msg, buffer, sizeof(buffer));
		any role = GetClientRoleUnfiltered(client);
		//any dyingRole = GetClientRoleUnfiltered(g_CurrentlyDyingClient);
		
		if(role == TR_Detective){role = TR_Innocent;}
		//if(dyingRole == TR_Detective){dyingRole = TR_Innocent;}
		
		//CASES
		//solo recieves killed_detective (detective is not a teammate)
		if(role == TR_Solo && StrEqual("#Treason_Killed_Detective", buffer, true))
		{
			//replace message with someone
			CreateSayTextDeferred(client, "#Treason_Killed_Someone");
			return Plugin_Handled;
		}
	}
	
    return Plugin_Continue;
}


// custom role handler functions
void ClearCustomRoles()
{
	for(int i = 0;i < MAXCUSTOMROLES; i++)
	{
		g_CustomRoles[i].id[0] = '\0';
	}
	if(g_cvDebug.BoolValue)
		PrintToServer("[TCR] Debug - Calling Global Forward \"OnClearCustomRoles()\"...");
	Call_StartForward(g_ClearRolesForward);
	Call_Finish();
}

void ClearClientCustomRoles()
{
	for(int i = 1;i <= MaxClients; i++)
	{
		g_TempDisabledClients[i] = false;
		int customRole = g_ClientRoles[i];
		if(customRole != 0 && IsClientInGame(i))
		{
			any class = GetEntProp(i, Prop_Send, "m_iClass");
			if(class != g_ClientClasses[i] && class == g_CustomRoles[customRole].underlyingClass)
			{
				SetEntProp(i, Prop_Send, "m_iClass", g_ClientClasses[i]);
			}
		}
		g_ClientRoles[i] = 0;
	}
}

int N_RegisterCustomRole(Handle plugin, int numParams)
{
	if(numParams<24) {
		PrintToServer("[TCR] Error - N_RegisterCustomRole failed due to an insufficient amount of parameters!");
		return -1;
	}
	
	//define variables
	char id[32];
	char displayName[32];
	any underlyingRole;
	any underlyingClass;
	int prevalence;
	int weight;
	int minPlayers;
	int maxPlayers;
	int minTraitors;
	int minInnocents;
	bool requireDetective;
	bool requireDoctor;
	int maxHealthBonus;
	bool displayAboveText;
	int roleColor[3];
	int roleTextBrightness;
	char playerModel[PLATFORM_MAX_PATH];
	bool useClassPlayerModels;
	char poleModel[PLATFORM_MAX_PATH];
	bool isConfirmed;
	bool discardRoleAbilities;
	bool discardRoleGadgets;
	bool keepClassAbility;
	any abilities[3];
	any gadgets[2];
	bool winIfLastAlive;
	
	//start to parse native
	//get prototype version
	int ptVersion = GetNativeCell(1);
	if(GetNativeString(2, id, 32) != SP_ERROR_NONE) {
		PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 2!");
		return -1;
	}
	
	if(g_cvDebug.BoolValue)
		PrintToServer("[TCR] Debug - (\"%s\") N_RegisterCustomRole detected prototype version \"%d\".", id, ptVersion);
		
	switch(ptVersion)
	{
		case 1:
		{
			// PROTOTYPE VERSION 1
			if(GetNativeString(3, displayName, 32) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 3!"); return -1;}
			underlyingRole = GetNativeCell(4);
			underlyingClass = GetNativeCell(5);
			prevalence = GetNativeCell(6);
			weight = GetNativeCell(7);
			minPlayers = GetNativeCell(8);
			maxPlayers = GetNativeCell(9);
			minTraitors = GetNativeCell(10);
			minInnocents = GetNativeCell(11);
			requireDetective = GetNativeCell(12);
			requireDoctor = GetNativeCell(13);
			maxHealthBonus = GetNativeCell(14);
			displayAboveText = GetNativeCell(15);
			if(GetNativeArray(16, roleColor, 3) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 16!"); return -1;}
			roleTextBrightness = GetNativeCell(17);
			if(GetNativeString(18, playerModel, PLATFORM_MAX_PATH) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 18!"); return -1;}
			useClassPlayerModels = GetNativeCell(19);
			if(GetNativeString(20, poleModel, PLATFORM_MAX_PATH) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 20!"); return -1;}
			discardRoleAbilities = GetNativeCell(21);
			discardRoleGadgets = GetNativeCell(22);
			keepClassAbility = GetNativeCell(23);
			if(GetNativeArray(24, abilities, 3) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 24!"); return -1;}
			if(GetNativeArray(25, gadgets, 2) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 25!"); return -1;}
			winIfLastAlive = GetNativeCell(26);
			
			//backwards compatibility
			isConfirmed = false;
		}
		case 2:
		{
			// PROTOTYPE VERSION 2
			if(GetNativeString(3, displayName, 32) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 3!"); return -1;}
			underlyingRole = GetNativeCell(4);
			underlyingClass = GetNativeCell(5);
			prevalence = GetNativeCell(6);
			weight = GetNativeCell(7);
			minPlayers = GetNativeCell(8);
			maxPlayers = GetNativeCell(9);
			minTraitors = GetNativeCell(10);
			minInnocents = GetNativeCell(11);
			requireDetective = GetNativeCell(12);
			requireDoctor = GetNativeCell(13);
			maxHealthBonus = GetNativeCell(14);
			displayAboveText = GetNativeCell(15);
			if(GetNativeArray(16, roleColor, 3) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 16!"); return -1;}
			roleTextBrightness = GetNativeCell(17);
			if(GetNativeString(18, playerModel, PLATFORM_MAX_PATH) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 18!"); return -1;}
			useClassPlayerModels = GetNativeCell(19);
			if(GetNativeString(20, poleModel, PLATFORM_MAX_PATH) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 20!"); return -1;}
			isConfirmed = GetNativeCell(21);
			discardRoleAbilities = GetNativeCell(22);
			discardRoleGadgets = GetNativeCell(23);
			keepClassAbility = GetNativeCell(24);
			if(GetNativeArray(25, abilities, 3) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 25!"); return -1;}
			if(GetNativeArray(26, gadgets, 2) != SP_ERROR_NONE) {PrintToServer("[TCR] Error - N_RegisterCustomRole failed at parameter 26!"); return -1;}
			winIfLastAlive = GetNativeCell(27);
		}
		default:
		{
			PrintToServer("[TCR] Error - N_RegisterCustomRole failed due to invalid prototype version \"%d\"!", ptVersion);
			return -1;
		}
	}
	
	return RegCustomRole
	(
		id,
		displayName,
		
		underlyingRole,
		underlyingClass,
		prevalence,
		weight,
		minPlayers,
		maxPlayers,
		minTraitors,
		minInnocents,
		requireDetective,
		requireDoctor,
		
		maxHealthBonus,
		
		displayAboveText,
		roleColor,
		roleTextBrightness,
		playerModel,
		useClassPlayerModels,
		poleModel,
		isConfirmed,
		
		discardRoleAbilities,
		discardRoleGadgets,
		keepClassAbility,
		abilities,
		gadgets,
		
		winIfLastAlive
	);
}

int RegCustomRole //prototype v2
(
	const char[] id,
	const char[] displayName,
	
	treasonRole underlyingRole,
	treasonClass underlyingClass,
	int prevalence,
	int weight,
	int minPlayers,
	int maxPlayers,
	int minTraitors,
	int minInnocents,
	bool requireDetective,
	bool requireDoctor,
	
	int maxHealthBonus,
	
	bool displayAboveText,
	int roleColor[3],
	int roleTextBrightness,
	const char[] playerModel,
	bool useClassPlayerModels,
	const char[] poleModel,
	bool isConfirmed,
	
	bool discardRoleAbilities,
	bool discardRoleGadgets,
	bool keepClassAbility,
	treasonAbility abilities[3],
	treasonGadget gadgets[2],
	
	bool winIfLastAlive
)
{
	//check if this ID is already registered
	for (int i = 1; i < MAXCUSTOMROLES; i++)
	{
		if(StrEqual(g_CustomRoles[i].id, id, false))
		{
			PrintToServer("[TCR] Error - Duplicate custom role ID \"%s\".", id);
			return -1;
		}
	}
	
	//iterate to find empty slot
	for (int i = 1; i < MAXCUSTOMROLES; i++)
	{
		if (!IsCustomRoleValid(i))
		{
			//check for invalid values
			if(id[0] == '\0')
			{
				PrintToServer("[TCR] A Custom Role tried to register with invalid text ID! This custom role will not be registered.");
				return -1;
			}
			if(displayName[0] == '\0')
			{
				PrintToServer("[TCR] A Custom Role tried to register with invalid displayName! This custom role will not be registered.");
				return -1;
			}
			if(underlyingRole != TR_Innocent && underlyingRole != TR_Traitor && underlyingRole != TR_Solo)
			{
				PrintToServer("[TCR] Custom Role ID \"%s\" tried to register with invalid underlyingRole! This custom role will not be registered.", id);
				return -1;
			}
			if(underlyingClass != TC_Light && underlyingClass != TC_Med && underlyingClass != TC_Heavy && underlyingClass != TC_None)
			{
				PrintToServer("[TCR] Custom Role ID \"%s\" tried to register with invalid underlyingClass! If you wish to not use an underlyingClass, use TC_None or TC_Invalid. This custom role will not be registered.", id);
				return -1;
			}
			
			//indentification
			strcopy(g_CustomRoles[i].id, sizeof(g_CustomRoles[].id), id);
			strcopy(g_CustomRoles[i].displayName, sizeof(g_CustomRoles[].displayName), displayName);
			
			//customrole handler data
			g_CustomRoles[i].underlyingRole = underlyingRole;
			g_CustomRoles[i].underlyingClass = underlyingClass;
			g_CustomRoles[i].prevalence = prevalence;
			g_CustomRoles[i].weight = weight;
			g_CustomRoles[i].minPlayers = minPlayers;
			g_CustomRoles[i].maxPlayers = maxPlayers;
			g_CustomRoles[i].minTraitors = minTraitors;
			g_CustomRoles[i].minInnocents = minInnocents;
			g_CustomRoles[i].requireDetective = requireDetective;
			g_CustomRoles[i].requireDoctor = requireDoctor;
			
			//stats
			g_CustomRoles[i].maxHealthBonus = maxHealthBonus;
			
			g_CustomRoles[i].displayAboveText = displayAboveText;
			//roleColor
			g_CustomRoles[i].roleColor[0] = roleColor[0];
			g_CustomRoles[i].roleColor[1] = roleColor[1];
			g_CustomRoles[i].roleColor[2] = roleColor[2];
			//roleTextBrightness
			g_CustomRoles[i].roleTextBrightness = roleTextBrightness;
			
			//models
			strcopy(g_CustomRoles[i].playerModel, sizeof(g_CustomRoles[].playerModel), playerModel);
			g_CustomRoles[i].useClassPlayerModels = useClassPlayerModels;
			strcopy(g_CustomRoles[i].poleModel, sizeof(g_CustomRoles[].poleModel), poleModel);
			g_CustomRoles[i].isConfirmed = isConfirmed;
			
			//doohickeys
			g_CustomRoles[i].discardRoleAbilities = discardRoleAbilities;
			g_CustomRoles[i].discardRoleGadgets = discardRoleGadgets;
			g_CustomRoles[i].keepClassAbility = keepClassAbility;
			g_CustomRoles[i].abilities[0] = abilities[0];
			g_CustomRoles[i].abilities[1] = abilities[1];
			g_CustomRoles[i].abilities[2] = abilities[2];
			g_CustomRoles[i].gadgets[0] = gadgets[0];
			g_CustomRoles[i].gadgets[1] = gadgets[1];
			
			//extra win conditions
			g_CustomRoles[i].winIfLastAlive = winIfLastAlive;

			//precache playerModel
			if(!useClassPlayerModels && !StrEqual(playerModel, "default", true) && !IsModelPrecached(playerModel))
			{
				if(PrecacheModel(playerModel, true) == 0)
				{PrintToServer("[TCR] Invalid model path in custom role \"%s\"! Register this custom role with playerModel \"default\" if you do not want to use a custom playermodel!", id);}
			}
			//or precache class playerModels
			else if(useClassPlayerModels && !StrEqual(playerModel, "default", true))
			{
				PrecacheClassModels(playerModel);
			}
			if(!StrEqual(poleModel, "default", true) && !IsModelPrecached(poleModel))
			{
				if(PrecacheModel(poleModel, true) == 0)
				{PrintToServer("[TCR] Invalid model path in custom role \"%s\"! Register this custom role with poleModel \"default\" if you do not want to use a custom pole model!", id);}
			}
			
			if(g_cvDebug.BoolValue)
				PrintToServer("[TCR] Debug - Custom role \"%s\" assigned to CustomRoleID %d.", id, i);
			return i;
		}
	}
	return -1;
}

void PrecacheClassModels(const char[] playerModel)
{
	char lightPath[PLATFORM_MAX_PATH];
	char mediumPath[PLATFORM_MAX_PATH];
	char heavyPath[PLATFORM_MAX_PATH];
	Format(lightPath, sizeof(lightPath), "%s%s", playerModel, "_light.mdl");
	Format(mediumPath, sizeof(mediumPath), "%s%s", playerModel, "_medium.mdl");
	Format(heavyPath, sizeof(heavyPath), "%s%s", playerModel, "_heavy.mdl");
	
	if
	(
		IsModelPrecached(lightPath)
	&&	IsModelPrecached(mediumPath)
	&&	IsModelPrecached(heavyPath)
	)	return;
	else if
	(
		PrecacheModel(lightPath, true) == 0
	||	PrecacheModel(mediumPath, true) == 0
	||	PrecacheModel(heavyPath, true) == 0
	)	PrintToServer("[TCR] Invalid class model prefix path or missing .mdl files \"%s\"! Your prefix path should NOT end in .mdl and should be valid when \"_light.mdl\", \"_medium.mdl\", and \"_heavy.mdl\" are appended to the end.", playerModel);
}

Action Timer_HudCustomRoles(Handle timer)
{
	//might as well check this here instead of creating another timer
	int soloLastAlive = IsSurvivorSoloLastAlive();
	if (soloLastAlive != 0)
	{
		SoloWin(soloLastAlive);
	}
	
	for(int i = 1;i <= MaxClients; i++)
	{
		if(IsClientInGame(i) && (GetClientState(i) == 0 || GetClientState(i) == 5) && IsCustomRoleValid(GetClientCustomRoleIndex(i)))		{
			int roleIndex = GetClientCustomRoleIndex(i);
			if(roleIndex>0 && !g_TempDisabledClients[i])
			{
				CustomRole role;
				role = g_CustomRoles[roleIndex];
				
				//display ui elements
				DisplayCustomRoleText(i, role);
			}
			
			//check to make sure this custom role is actually being enforced
			//this disables zombie traitors that have unintended custom roles still
			int iRoleId = GetClientRoleID(i);
			int underlyingRoleID;
			switch(g_CustomRoles[roleIndex].underlyingRole)
			{
				case TR_Innocent: underlyingRoleID = 1;
				case TR_Traitor: underlyingRoleID = 2;
				case TR_Solo: underlyingRoleID = 1;
			}
			//if roleid != intended && roleid != annihilation (solo dead)
			if(iRoleId != underlyingRoleID && iRoleId != 5)
			{g_ClientRoles[i] = 0;}
		}
	}
	return Plugin_Continue;
}

void DisplayCustomRoleText(int client, CustomRole role)
{
	if(GetClientState(client) == 0 || GetClientState(client) == 5)
	{
		if(role.underlyingRole == TR_Solo)
		{
			int brightness = role.roleTextBrightness;
			SetHudTextParams(ROLE_BACKGROUND_X, ROLE_BACKGROUND_Y, 3.0, role.roleColor[0], role.roleColor[1], role.roleColor[2], 127, 0, 0.0, 0.0, 0.0);
			ShowHudText(client, -1, "▄▄▄▄▄");
			SetHudTextParams(ROLE_SOLOTEXT_X, ROLE_TEXT_Y, 3.0, brightness, brightness, brightness, 127, 0, 0.0, 0.0, 0.0);
			ShowHudText(client, -1, "Solo");
		}
		if(role.displayAboveText)
		{
			SetHudTextParams(ROLE_LEFTTEXT_X, ROLE_ABOVETEXT_Y, 3.0, 255, 255, 255, 127, 0, 0.0, 0.0, 0.0);
			ShowHudText(client, -1, role.displayName);
		}
	}
}

void GiveClassAbility(int client)
{
	switch(GetClientClass(client))
	{
		case TC_Light: AddClientAbility(client, TA_Adrenaline);
		case TC_Med: AddClientAbility(client, TA_Medkit);
		case TC_Heavy: AddClientAbility(client, TA_Shield);
	}
}

void InitClientCustomRoles()
{
	for(int i = 1;i <= MaxClients; i++)
	{
		if(IsClientInGame(i) && (GetClientState(i) == 0 || GetClientState(i) == 5) && IsCustomRoleValid(GetClientCustomRoleIndex(i)))
		{
			InitClientCustomRole(i);
		}
	}
}

void InitClientCustomRole(int client)
{
	int roleIndex = GetClientCustomRoleIndex(client);
	if(roleIndex>0 && !g_TempDisabledClients[client])
	{
		CustomRole role;
		role = g_CustomRoles[roleIndex];
		
		if(role.underlyingRole == TR_Solo && GetClientRoleID(client) == TR_Annihilator)
		{
			SetClientRoleID(client, 1);
		}
		
		//ABILITIES AND GADGETS ARE INITIALIZED FROM tcr_events.sp `E_TCR_CluesSpawn` since TAPI 2.0
		// E_TCR_CluesSpawn triggers InitAllCustomRoleAbilitiesAndGadgets()
		
		//set class if desired
		if(role.underlyingClass != TC_None)
		{SetEntProp(client, Prop_Send, "m_iClass", role.underlyingClass);}
		
		//display ui elements
		DisplayCustomRoleText(client, role);
		
		//set playerModel
		char currentModel[PLATFORM_MAX_PATH];
		GetClientModel(client, currentModel, sizeof(currentModel));
		if(!StrEqual(role.playerModel, "default", true) && !StrEqual(role.playerModel, currentModel, false))
		{
			if(!role.useClassPlayerModels && IsModelPrecached(role.playerModel))
			{
				SetEntityModel(client, role.playerModel);
			}
			else if(role.useClassPlayerModels)
			{
				SetClassModel(client, roleIndex);
			}
		}
	}
}

void InitAllCustomRoleAbilitiesAndGadgets()
{
	for(int i = 1; i <= MaxClients; i++)
	{
		int customRoleIndex = GetClientCustomRoleIndex(i);
		if(IsCustomRoleValid(customRoleIndex))
			InitClientCustomRoleAbilitiesAndGadgets(i, customRoleIndex);
	}
}

void InitClientCustomRoleAbilitiesAndGadgets(int client, int customRoleIndex)
{
	CustomRole role;
	role = g_CustomRoles[customRoleIndex];
	
	if(role.discardRoleAbilities)
		ResetClientAbilities(client);
	if(role.discardRoleGadgets)
		ResetClientGadgets(client);
	
	if(role.keepClassAbility)
		GiveClassAbility(client);
	
	//add desired abilities and gadgets
	AddClientAbility(client, role.abilities[0]);
	AddClientAbility(client, role.abilities[1]);
	AddClientAbility(client, role.abilities[2]);
	AddClientGadget(client, role.gadgets[0]);
	AddClientGadget(client, role.gadgets[1]);
}

void InitClientCustomRoleHealth(int client)
{
	CustomRole role;
	role = g_CustomRoles[GetClientCustomRoleIndex(client)];
		
	//set maxHealth and Health to +Bonus;
	int maxHealth = GetEntProp(client, Prop_Send, "m_iMaxHealth");
	int health = GetEntProp(client, Prop_Send, "m_iHealth");
	SetEntProp(client, Prop_Send, "m_iMaxHealth", maxHealth + role.maxHealthBonus);
	SetEntProp(client, Prop_Send, "m_iHealth", health + role.maxHealthBonus);
}

void SetClassModel(int client, int roleIndex)
{
	CustomRole role;
	role = g_CustomRoles[roleIndex];

	switch(GetClientClass(client))
	{
		case TC_None:
		{
			SetEntityModel(client, role.playerModel);
		}
		case TC_Light:
		{
			char lightPath[PLATFORM_MAX_PATH];
			Format(lightPath, sizeof(lightPath), "%s%s", role.playerModel, "_light.mdl");
			SetEntityModel(client, lightPath);
		}
		case TC_Med:
		{
			char mediumPath[PLATFORM_MAX_PATH];
			Format(mediumPath, sizeof(mediumPath), "%s%s", role.playerModel, "_medium.mdl");
			SetEntityModel(client, mediumPath);
		}
		case TC_Heavy:
		{
			char heavyPath[PLATFORM_MAX_PATH];
			Format(heavyPath, sizeof(heavyPath), "%s%s", role.playerModel, "_heavy.mdl");
			SetEntityModel(client, heavyPath);
		}
	}
}

void AssignCustomRoles()
{
	//get the convars for later
	int minCustomTraitors = g_cvMinCustomRolesTraitor.IntValue;
	int minCustomInnocents = g_cvMinCustomRolesInnocent.IntValue;
	int minCustomSolos = g_cvMinCustomRolesSolo.IntValue;
	int maxCustomTraitors = g_cvMaxCustomRolesTraitor.IntValue;
	int maxCustomInnocents = g_cvMaxCustomRolesInnocent.IntValue;
	int maxCustomSolos = g_cvMaxCustomRolesSolo.IntValue;
	
	//all this math is unnecessary if we aren't going to end up assigning ANY roles
	if(maxCustomTraitors == 0 && maxCustomInnocents == 0 && maxCustomSolos == 0)
	{return;}

	int validInnocents[T_MAXPLAYERS];
	int countInnocents = 0; //numerical count
	int validTraitors[T_MAXPLAYERS];
	int countTraitors = 0; //numerical count
	int countPlayers = 0; //numerical count
	bool detectiveExists = false;
	bool doctorExists = false;
	
	//iterate through all possible clients
	for(int i = 1;i <= MaxClients; i++)
	{
		//if client is valid for role assign
		if(IsClientInGame(i) && GetClientState(i) == 0 && !IsFakeClient(i))
		{
			//add this player to the playercount
			countPlayers++;
			
			//check client role
			int role = GetClientRole(i);
			switch(role)
			{
				//populate role counts and validClient arrays
				case TR_Innocent: {validInnocents[countInnocents] = i; countInnocents++;}
				case TR_Traitor: {validTraitors[countTraitors] = i; countTraitors++;}
				case TR_Detective: {detectiveExists = true;}
				case TR_Doctor: {doctorExists = true;}
			}
		}
	}
	
	//if theres no players, stop here
	if(countPlayers < 1) {return;}
	
	int roleCandidatesTraitor[MAXCUSTOMROLES];
	int roleCandidatesInnocent[MAXCUSTOMROLES];
	int roleCandidatesSolo[MAXCUSTOMROLES];
	int roleCountTraitor = 0; //numerical count
	int roleCountInnocent = 0; //numerical count
	int roleCountSolo = 0; //numerical count
	int roleCountTotal = 0; //numerical count
	int totalWeightTraitor = 0;
	int totalWeightInnocent = 0;
	int totalWeightSolo = 0;
	int totalWeightTotal = 0;
	//iterate through all possible customroles
	for(int i = 1; i < MAXCUSTOMROLES; i++)
	{
		//if customrole is valid
		if(IsCustomRoleValid(i))
		{
			//get the CustomRole enum struct data
			CustomRole role;
			role = g_CustomRoles[i];
			
			//continue with this candidate if it meets all the conditions and wins the individual diceroll
			if
			(
				//if the weight is valid
				role.weight > 0
				//and the prevalence is valid
			&&	role.prevalence > 0
				//and it wins the individual diceroll
			&&	GetRandomInt(1, role.prevalence) == 1
				//and all the appearance conditions are met
			&&	countPlayers >= role.minPlayers
			&& 	countPlayers <= role.maxPlayers
			&&	countTraitors >= role.minTraitors
			&&	countInnocents >= role.minInnocents
			&&	(!role.requireDetective || detectiveExists)
			&&	(!role.requireDoctor || doctorExists)
			)
			{
				switch(role.underlyingRole)
				{
					case TR_Traitor:
					{
						//make this role a candidate and count it
						roleCandidatesTraitor[roleCountTraitor] = i; roleCountTraitor++;
						//add the role's weight to the total
						totalWeightTraitor += role.weight;
					}
					case TR_Innocent:
					{
						//make this role a candidate and count it
						roleCandidatesInnocent[roleCountInnocent] = i; roleCountInnocent++;
						//add the role's weight to the total
						totalWeightInnocent += role.weight;
					}
					case TR_Solo:
					{
						//make this role a candidate and count it
						roleCandidatesSolo[roleCountSolo] = i; roleCountSolo++;
						//add the role's weight to the total
						totalWeightSolo += role.weight;
					}
					default:
					{
						PrintToServer("[TCR] Custom Role ID \"%s\" uses an invalid underlying role! This custom role will be ignored.", role.id);
					}
				}
				//count this role in the overall total count
				roleCountTotal++;
				//add the role's weight to the overall total weight
				totalWeightTotal += role.weight;
			}
		}
	}
	
	//if theres no role candidates, just forget it bro...
	if(roleCountTotal == 0 || totalWeightTotal <= 0) {return;}

	//clamp the minCustom and maxCustom to the possible values
	maxCustomTraitors = ClampInt(maxCustomTraitors, 0, roleCountTraitor);
	maxCustomInnocents = ClampInt(maxCustomInnocents, 0, roleCountInnocent);
	maxCustomSolos = ClampInt(maxCustomSolos, 0, roleCountSolo);
	minCustomTraitors = ClampInt(minCustomTraitors, 0, maxCustomTraitors);
	minCustomInnocents = ClampInt(minCustomInnocents, 0, maxCustomInnocents);
	minCustomSolos = ClampInt(minCustomSolos, 0, maxCustomSolos);
	
	//create desiredRoleCount ints with 0 as default
	int desiredRolesTraitor = 0;
	int desiredRolesInnocent = 0;
	int desiredRolesSolo = 0;

	if(maxCustomTraitors > 0)
	{
		//select the amount of custom traitor roles we want
		desiredRolesTraitor = GetRandomInt(minCustomTraitors, maxCustomTraitors);
	}
	if(maxCustomInnocents > 0)
	{
		//select the amount of custom innocent roles we want
		desiredRolesInnocent = GetRandomInt(minCustomInnocents, maxCustomInnocents);
	}
	if(maxCustomSolos > 0)
	{
		//select the amount of custom solo roles we want
		desiredRolesSolo = GetRandomInt(minCustomSolos, maxCustomSolos);
	}
	
	//do weighted selection for custom traitor roles, then randomly assign them
	//if desiredRolesTraitor is 0, this loop never runs (no traitor roles are assigned)
	for(int i = 0; i < desiredRolesTraitor; i++)
	{
		//check if there are actually any roles to be selected. if there are none, don't try to assign any
		if(roleCountTraitor < 1 || totalWeightTraitor <= 0) {break;}
		//select a role from the candidate array
		int selectedRole = SelectRandomWeightedRoleCandidate(totalWeightTraitor, roleCountTraitor, roleCandidatesTraitor);
		//panic and break if (selectedRole == -1)
		if(selectedRole == -1) {break;}
		//get the role's index
		int selectedRoleIndex = roleCandidatesTraitor[selectedRole];
		//assign the selected role to a random client from the client candidate array
		int assignedClient = AssignCustomRoleToRandomClientCandidate(selectedRoleIndex, countTraitors, validTraitors);
		//panic and break if (assignedClient == -1)
		if(assignedClient == -1) {break;}
		//init the custom hp bonus of the custom role to this client
		InitClientCustomRoleHealth(validTraitors[assignedClient]);
		//remove the client (that we assigned the custom role to) from the array of valid clients
		validTraitors[assignedClient] = 0;
		//remove the now-selected role from the total weight, in preparation for if (desiredRoles > 1)
		totalWeightTraitor -= g_CustomRoles[selectedRoleIndex].weight;
		//remove the now-selected role from the candidate pool, in preparation for if (desiredRoles > 1)
		roleCandidatesTraitor[selectedRole] = 0;
		//DON'T remove the now-selected role from the candidate count, in preparation for if (desiredRoles > 1)
		//this is because the SelectRandomWeightedRoleCandidate function assumes that the size of the candidates is the same,
		//-just with some array members set to 0 to indicate a removed/ignorable role
	}
	
	//do weighted selection for custom innocent roles, then randomly assign them
	//if desiredRolesInnocent is 0, this loop never runs (no innocent roles are assigned)
	for(int i = 0; i < desiredRolesInnocent; i++)
	{
		//check if there are actually any roles to be selected. if there are none, don't try to assign any
		if(roleCountInnocent < 1 || totalWeightInnocent <= 0) {break;}
		//select a role from the candidate array
		int selectedRole = SelectRandomWeightedRoleCandidate(totalWeightInnocent, roleCountInnocent, roleCandidatesInnocent);
		//panic and break if (selectedRole == -1)
		if(selectedRole == -1) {break;}
		//get the role's index
		int selectedRoleIndex = roleCandidatesInnocent[selectedRole];
		//assign the selected role to a random client from the client candidate array
		int assignedClient = AssignCustomRoleToRandomClientCandidate(selectedRoleIndex, countInnocents, validInnocents);
		//panic and break if (assignedClient == -1)
		if(assignedClient == -1) {break;}
		//init the custom hp bonus of the custom role to this client
		InitClientCustomRoleHealth(validInnocents[assignedClient]);
		//remove the client (that we assigned the custom role to) from the array of valid clients
		validInnocents[assignedClient] = 0;
		//remove the now-selected role from the total weight, in preparation for if (desiredRoles > 1)
		totalWeightInnocent -= g_CustomRoles[selectedRoleIndex].weight;
		//remove the now-selected role from the candidate pool, in preparation for if (desiredRoles > 1)
		roleCandidatesInnocent[selectedRole] = 0;
		//DON'T remove the now-selected role from the candidate count, in preparation for if (desiredRoles > 1)
		//this is because the SelectRandomWeightedRoleCandidate function assumes that the size of the candidates is the same,
		//-just with some array members set to 0 to indicate a removed/ignorable role
	}
	
	//do weighted selection for custom solo roles, then randomly assign them
	//if desiredRolesSolo is 0, this loop never runs (no solo roles are assigned)
	for(int i = 0; i < desiredRolesSolo; i++)
	{
		//check if there are actually any roles to be selected. if there are none, don't try to assign any
		if(roleCountSolo < 1 || totalWeightSolo <= 0) {break;}
		//select a role from the candidate array
		int selectedRole = SelectRandomWeightedRoleCandidate(totalWeightSolo, roleCountSolo, roleCandidatesSolo);
		//panic and break if (selectedRole == -1)
		if(selectedRole == -1) {break;}
		//get the role's index
		int selectedRoleIndex = roleCandidatesSolo[selectedRole];
		//assign the selected role to a random client from the client candidate array
		int assignedClient = AssignCustomRoleToRandomClientCandidate(selectedRoleIndex, countInnocents, validInnocents);
		//panic and break if (assignedClient == -1)
		if(assignedClient == -1) {break;}
		//init the custom hp bonus of the custom role to this client
		InitClientCustomRoleHealth(validInnocents[assignedClient]);
		//remove the client (that we assigned the custom role to) from the array of valid clients
		validInnocents[assignedClient] = 0;
		//remove the now-selected role from the total weight, in preparation for if (desiredRoles > 1)
		totalWeightSolo -= g_CustomRoles[selectedRoleIndex].weight;
		//remove the now-selected role from the candidate pool, in preparation for if (desiredRoles > 1)
		roleCandidatesSolo[selectedRole] = 0;
		//DON'T remove the now-selected role from the candidate count, in preparation for if (desiredRoles > 1)
		//this is because the SelectRandomWeightedRoleCandidate function assumes that the size of the candidates is the same,
		//-just with some array members set to 0 to indicate a removed/ignorable role
	}
	
	//now that we are done, init the roles
	InitClientCustomRoles();
	return;
}

int SelectRandomWeightedRoleCandidate(int totalWeight, int candidateCount, int[] candidates)
{
	//weighted dice roll
	int roll = GetRandomInt(1, totalWeight);
	int running = 0;
	
	//iterate through all role candidates
	for (int c = 0; c < candidateCount; c++)
	{
		int roleIndex = candidates[c];
		if(roleIndex == 0)
		{continue;}
		
		running += g_CustomRoles[roleIndex].weight;
		
		if (roll <= running)
		{return c;}
	}
	return -1;
}

int AssignCustomRoleToRandomClientCandidate(int customRoleIndex, int candidateCount, int[] candidates)
{
	if(customRoleIndex <= 0)
	{
		return -1;
	}
	if(candidateCount == 0)
	{
		if(g_cvDebug.BoolValue)
			PrintToServer("[TCR] Debug - No valid candidates for Custom Role Index %d.", customRoleIndex);
		return -1;
	}
	
	//make an array that only includes the valid clients
	int validCandidates[T_MAXPLAYERS];
	int validCount = 0;
	for(int c = 0; c < candidateCount; c++)
	{
		int client = candidates[c];
		if(client > 0 && IsClientInGame(client))
		{
			validCandidates[validCount] = client;
			validCount++;
		}
	}
	
	//if no valid candidates, just give up
	if(validCount == 0)
	{return -1;}
	
	//pick a random index of validCandidates
	int randomClientValidCandidate = GetRandomInt(0, validCount-1);
	int randomClient = validCandidates[randomClientValidCandidate];
	
	//if randomClient is recentlyassigned and isnt the only one, roll again
	if(validCount > 1 && g_RecentlySelectedSoloClients[randomClient] && g_CustomRoles[customRoleIndex].underlyingRole == TR_Solo)
	{
		g_RecentlySelectedSoloClients[randomClient] = false;
		randomClientValidCandidate = GetRandomInt(0, validCount-1);
		randomClient = validCandidates[randomClientValidCandidate];
		
		//if randomClient is once again a recentlyassigned one, just reset the entire array
		if(g_RecentlySelectedSoloClients[randomClient])
		{
			for(int i = 1; i <= MaxClients; i++)
			{
				g_RecentlySelectedSoloClients[i] = false;
			}
		}
	}
	
	//find the candidate index that holds the client we are about to return
	int finalClientCandidateIndex = 0;
	for(int c = 0; c < candidateCount; c++)
	{
		int client = candidates[c];
		if(client > 0 && randomClient == client)
		{
			finalClientCandidateIndex = c;
		}
	}
	
	//assign the customrole to the randomly selected index
	SetClientCustomRole(randomClient, customRoleIndex);
	//set this client as recentlyassigned if they are solo
	if(g_CustomRoles[customRoleIndex].underlyingRole == TR_Solo)
	{g_RecentlySelectedSoloClients[randomClient] = true;}
	//fix the bug where innocents are glowing for traitors for whatever reason
	if(g_CustomRoles[customRoleIndex].underlyingRole != TR_Traitor)
	{SetEntProp(randomClient, Prop_Send, "m_bGlowEnabled", 0, 1, 2);}
	
	//return the candidate index of candidates[] that we are assigning a custom role to the client index of
	return finalClientCandidateIndex;
}

void TempDisableRatingPunishments()
{
	ServerCommand("t_rating_kill_teammate_innocents 0");
	ServerCommand("t_rating_kill_teammate_traitors 0");
}

int FindClosestRagdollToEntity(int ent)
{
	float maxDistance = 50.0;
	float entPos[3];
	GetEntPropVector(ent, Prop_Send, "m_vecOrigin", entPos);

	int closestRagdoll = INVALID_ENT_REFERENCE;
	float closestDistance = maxDistance;

	for (int client = 1; client <= MaxClients; client++)
	{
		if (!IsClientInGame(client))
			continue;

		if (IsPlayerAlive(client))
			continue;

		int ragdoll = GetEntPropEnt(client, Prop_Send, "m_hRagdoll");

		if (ragdoll <= MaxClients || !IsValidEntity(ragdoll))
			continue;

		float ragPos[3];
		GetEntPropVector(ragdoll, Prop_Send, "m_vecOrigin", ragPos);

		float distance = GetVectorDistance(entPos, ragPos);

		if (distance < closestDistance)
		{
			closestDistance = distance;
			closestRagdoll = ragdoll;
		}
	}

	return closestRagdoll;
}

Action Timer_HandleClientKilled(Handle timer, any userid)
{
	int client = GetClientOfUserId(userid);
	g_TempDisabledClients[client] = true;
	HandleClientRagdoll(client);
	CheckForLastInnocent();
	CheckForUnnaturalWin();
	return Plugin_Stop;
}

void HandleClientRagdoll(int client)
{
	//check valid client
	if (client <= 0 || client > MaxClients || !IsClientInGame(client)) {return;}
	//get client ragdoll
	int ragdoll = GetEntPropEnt(client, Prop_Send, "m_hRagdoll");
	if (ragdoll <= MaxClients || !IsValidEntity(ragdoll)) {return;}
	
	
	//if client has custom role
	int customRoleIndex = GetClientCustomRoleIndex(client);
	if(customRoleIndex < 1) {return;}
	
	//get customrole
	CustomRole role;
	role = g_CustomRoles[customRoleIndex];
	
	//if custom role is solo
	if(role.underlyingRole == TR_Solo)
	{
		//make ragdoll role redacted
		SetEntProp(ragdoll, Prop_Send, "m_nRole", 6);
		//make client orange
		SetClientRoleID(client, TR_Annihilator);
	}
}

void HandlePoleEntity(int pole)
{
	//find the closest ragdoll to the pole
	int ragdoll = FindClosestRagdollToEntity(pole);
	if (ragdoll <= MaxClients || !IsValidEntity(ragdoll)) return;
	//get the owner client of the ragdoll
	int client = GetEntPropEnt(ragdoll, Prop_Send, "m_hOwnerEntity");
	
	//if custom role is valid
	int customRoleIndex = GetClientCustomRoleIndex(client);
	if(customRoleIndex < 1) return;
	
	//get customrole
	CustomRole role;
	role = g_CustomRoles[customRoleIndex];
	
	//if custom role has a poleModel
	if(IsModelPrecached(role.poleModel))
		SetEntityModel(pole, role.poleModel);
}

void CheckForLastInnocent()
{
	int innocentCount = 0;
	// count the alive innocents, not including solos
	for(int i = 1;i <= MaxClients; i++)
	{
		if(!IsClientInGame(i)) continue;
		
		any role = GetClientRole(i);
		if(role == TR_Innocent || role == TR_Detective || role == TR_Doctor)
		{
			innocentCount++;
		}
	}
	
	if(innocentCount == 1)
	{
		Event event = CreateEvent("last_innocent", true);
		event.Fire();
		return;
	}
}

// returns client if any solo role with winIfLastAlive is alive
int IsSurvivorSoloAlive()
{
	for(int i = 1; i <= MaxClients; i++)
	{
		if(!IsClientInGame(i)) continue;
		if(GetClientState(i) != TS_Default) continue;
		if(GetClientRole(i) != TR_Solo) continue;
		
		int cr = GetClientCustomRoleIndex(i);
		if(IsCustomRoleValid(cr) && g_CustomRoles[cr].winIfLastAlive)
			return i;
	}
	return 0;
}

// returns a client index if a solo role with winIfLastAlive is the last alive
int IsSurvivorSoloLastAlive()
{
	int playerCount = 0;
	int survivorAlive = 0;
	for(int i = 1;i <= MaxClients; i++)
	{
		if(!IsClientInGame(i)) {continue;}
		if(GetClientState(i) != 0 && GetClientState(i) != 5) {continue;}
		
		playerCount++;
		
		int cr = GetClientCustomRoleIndex(i);
		if(IsCustomRoleValid(cr) && GetClientRole(i) == TR_Solo)
		{
			if(g_CustomRoles[cr].winIfLastAlive)
			{
				survivorAlive = i;
			}
		}
	}
	if(playerCount == 1 && survivorAlive != 0)
		return survivorAlive;
	
	return 0;
}

void SoloWin(int client)
{
	g_forceWinActive = false;
	int customRoleIndex = GetClientCustomRoleIndex(client);
	Call_StartForward(g_SoloWinForward);
	Call_PushCell(client);
	Call_PushCell(customRoleIndex);
	Call_Finish();
	ForceEndRoundDeferred(TE_Solo, client);
}

MRESReturn Detour_EndRound(Address pThis, DHookParam hParams)
{
	if(g_cvIgnoreWinConditions.IntValue == 1)
	{return MRES_Supercede;}
	if(g_bDisableEndRoundDetour)
	{return MRES_Ignored;}
	
	int winner = DHookGetParam(hParams, 1);
	int reason = DHookGetParam(hParams, 2);
	int arg3 = DHookGetParam(hParams, 3);
	int arg4 = DHookGetParam(hParams, 4);
	int arg5 = DHookGetParam(hParams, 5);
	int arg6 = DHookGetParam(hParams, 6);
	
	if(g_cvDebug.BoolValue) {
		PrintToServer("[TCR] Debug - EndRound caught: this=%x winner=%d reason=%d, forceMapReset=%d switchTeams=%d dontAddScore=%d final=%d",
		pThis, winner, reason, arg3, arg4, arg5, arg6);
	}
	
	//start endround logic checks
	int soloLastAlive = IsSurvivorSoloLastAlive();
	int soloAlive = IsSurvivorSoloAlive();
	
	if(g_forceWinActive)
	{
		//this gets reset in the event call later
		//g_forceWinActive = false;
		//g_cvDataForceWinActive.SetInt(0);
		
		if(endConditionOverride != -1)
		{
			DHookSetParam(hParams, 2, endConditionOverride);
			reason = endConditionOverride;
			endConditionOverride = -1;
		}
		if(winnerOverride != -1)
		{
			DHookSetParam(hParams, 1, winnerOverride);
			winner = winnerOverride;
			winnerOverride = -1;
		}
		if(g_cvDebug.BoolValue)
			PrintToServer("[TCR] Debug - Calling Global Forward \"OnTreasonRoundEnd()\"...");
		Call_StartForward(g_RoundEndForward);
		Call_PushCell(winner);
		Call_PushCell(reason);
		Call_Finish();
		return MRES_ChangedHandled;
	}
	else if (soloLastAlive != 0 && reason != 3) //if soloAlive and reason is NOT time
	{
		if(g_cvDebug.BoolValue)
			PrintToServer("[TCR] Debug - Calling Global Forward \"OnTreasonRoundEnd()\"...");
		Call_StartForward(g_RoundEndForward);
		Call_PushCell(winner);
		Call_PushCell(reason);
		Call_Finish();
		SoloWin(soloLastAlive);
		return MRES_Supercede;
	}
	else if(soloAlive != 0 && reason == 1) //if soloAlive and reason is teamwin and theres no forcewin
	{
		if(g_cvDataForceWinActive.IntValue == 0)
		{
			if(g_cvDebug.BoolValue)
				PrintToServer("[TCR] Debug - Calling Global Forward \"OnSoloStoppedRoundEnd()\"...");
			Call_StartForward(g_SoloStoppedRoundEndForward);
			Call_PushCell(soloAlive);
			Call_Finish();
		}
		
		int innocentsAlive = 0;
		for(int i = 1;i <= MaxClients; i++)
		{
			if(!IsClientInGame(i)) {continue;}
			
			any role = GetClientRole(i);
			// find if there is an alive innocent type and count them
			if(role == TR_Innocent || role == TR_Detective || role == TR_Doctor)
			{
				innocentsAlive++;
			}
		}
		
		if(innocentsAlive == 1)
		{
			Event newEvent = CreateEvent("last_innocent", true);
			newEvent.Fire();
		}
		
		return MRES_Supercede;
	}
	
	if(g_cvDebug.BoolValue)
		PrintToServer("[TCR] Debug - Calling Global Forward \"OnTreasonRoundEnd()\"...");
	Call_StartForward(g_RoundEndForward);
	Call_PushCell(winner);
	Call_PushCell(reason);
	Call_Finish();
	return MRES_Ignored;
}

void AddFolderToDownloadsTable(const char[] path)
{
    DirectoryListing dir = OpenDirectory(path);

    if (dir == null && g_cvDebug.BoolValue)
    {
        PrintToServer("[TCR] Debug - Failed to open specified directory: %s", path);
        return;
    }

    char entry[PLATFORM_MAX_PATH];
    FileType type;

    while (dir.GetNext(entry, sizeof(entry), type))
    {
        // skip . and ..
        if (entry[0] == '.')
            continue;

        char fullPath[PLATFORM_MAX_PATH];
        FormatEx(fullPath, sizeof(fullPath), "%s/%s", path, entry);

        if (type == FileType_Directory)
        {
            AddFolderToDownloadsTable(fullPath); // recursion
        }
        else if (type == FileType_File)
        {
            AddFileToDownloadsTable(fullPath);
        }
    }

    delete dir;
}

void CheckForUnnaturalWin()
{
	int soloAlive = IsSurvivorSoloAlive();
	int ainnocentsAlive = 0;
	int atraitorsAlive = 0;
	bool annihilation = false;
	for(int i = 1;i <= MaxClients; i++)
	{
		if(!IsClientInGame(i)) {continue;}
		
		any role = GetClientRole(i);
		// find if there is an alive innocent type and count them
		if(role == TR_Innocent || role == TR_Detective || role == TR_Doctor)
		{
			ainnocentsAlive++;
		}
		if(role == TR_Traitor)
		{
			atraitorsAlive++;
		}
		if(role == TR_Annihilator)
		{
			annihilation = true;
		}
	}
	
	if(!annihilation && soloAlive == 0 && ainnocentsAlive == 0)
	{
		ForceEndRoundDeferred(TE_TeamWin, 2);
	}
	else if(!annihilation && soloAlive == 0 && atraitorsAlive == 0)
	{
		ForceEndRoundDeferred(TE_TeamWin, 1);
	}
}

//client index to recieve message, localization token
void CreateSayText(int client, const char[] token)
{
	Handle umsg = StartMessageOne("SayText", client);
	BfWrite bfw = UserMessageToBfWrite(umsg);
	bfw.WriteByte(client);
	bfw.WriteString(token);
	EndMessage();
}
void CreateSayTextDataPack(DataPack pack)
{
    pack.Reset();

    int client = pack.ReadCell();

    char token[128];
    pack.ReadString(token, sizeof(token));

    delete pack;

    CreateSayText(client, token);
}
void CreateSayTextDeferred(int client, const char[] token)
{
	DataPack pack = new DataPack();
    pack.WriteCell(client);
    pack.WriteString(token);

    RequestFrame(CreateSayTextDataPack, pack);
}

// utility functions for kill counts

void InitKillArrays()
{
	for(int i = 0; i<=MaxClients; i++)
	{
		g_CorrectKills[i] = 0;
		g_IncorrectKills[i] = 0;
	}
}

void IncrementKillCount(int killer, int victim)
{
	if(IsClientInGame(killer) && IsClientInGame(victim))
	{
		any kRole = GetClientRoleUnfiltered(killer);
		any vRole = GetClientRoleUnfiltered(victim);
		
		//convert confirmed innocent roles to innocent since they are the same team
		if(kRole == TR_Detective || kRole == TR_Doctor) {kRole = TR_Innocent;}
		if(vRole == TR_Detective || vRole == TR_Doctor) {vRole = TR_Innocent;}
		
		//cross-team kills not including solos
		if(kRole == vRole && kRole != TR_Solo)
		{
			g_IncorrectKills[killer]++;
		}
		//all solo kills are correct
		else if(kRole == TR_Solo || vRole == TR_Solo)
		{
			g_CorrectKills[killer]++;
		}
		//annihilation is always correct
		else if(kRole == TR_Annihilator)
		{
			g_CorrectKills[killer]++;
		}
		
		OverrideClientKillCounts(killer);
	}
}

void OverrideClientKillCounts(int client)
{
	SetEntData(client, g_CorrectKillsOffset, g_CorrectKills[client], 1, true);
	SetEntData(client, g_IncorrectKillsOffset, g_IncorrectKills[client], 1, true);
}

void OverrideAllKillCounts()
{
	for(int i = 1; i <= MaxClients; i++)
	{
		if(IsClientInGame(i))
		{
			OverrideClientKillCounts(i);
		}
	}
}

//sendproxy hooks
Action Proxy_OnModelIndex(int entity, const char[] propname, int &iValue, int element, int client)
{
	
    // entity = source of model index data
    // client = reciever
    // iValue = current server-sided model index
    
    // ignore non-client recievers
    if (client < 1 || client > MaxClients || !IsClientInGame(client))
    {
        return Plugin_Continue;
    }
	
	//send each client their own model no matter what
	if(client == entity)
	{
		return Plugin_Continue;
	}
	
	int entityCustomRoleIndex = GetClientCustomRoleIndex(entity);
	any clientState = GetClientState(client);
    
    // if entity has custom role...
    if (entityCustomRoleIndex != 0)
    {
		// if custom role is intended to be revealed/confirmed, continue
		if(GetCustomRoleIsConfirmed(entityCustomRoleIndex))
		{
			return Plugin_Continue;
		}
		// if viewer client is alive or injured (and custom role isnt confirmed)
		else if(clientState == TS_Default || clientState == TS_Injured)
		{
			// BRANCH: override the model value to hide the true customrole model
			int modelIndex = -1;
			int class = GetClientClass(entity);
			//get the disguise model based on class rather than the actual modelPath
			switch(class)
			{
				case TC_Light:
				{
					modelIndex = PrecacheModel("models/player/mafia_light.mdl");
					iValue = modelIndex;
				}
				case TC_Med:
				{
					modelIndex = PrecacheModel("models/player/mafia_medium.mdl");
					iValue = modelIndex;
				}
				case TC_Heavy:
				{
					modelIndex = PrecacheModel("models/player/mafia_heavy.mdl");
					iValue = modelIndex;
				}
				default: {
					PrintToServer("[TCR] Error - Proxy_OnModelIndex \"override model\" logic branch resulted in default inside of switch(class).");
					return Plugin_Continue;
				}
			}
            
            // force the client to recieve the new version of iValue (model index)
            return Plugin_Changed; 
		}
    }
    return Plugin_Continue;
}

//deferred forceendround
void ForceEndRoundDataPack(DataPack pack)
{
    pack.Reset();
	int reason = pack.ReadCell();
    int winner = pack.ReadCell();
    delete pack;

    ForceEndRound(reason, winner);
}
void ForceEndRoundDeferred(int reason, int winner)
{
	g_bDisableEndRoundDetour = true;
	DataPack pack = new DataPack();
	pack.WriteCell(reason);
    pack.WriteCell(winner);

    RequestFrame(ForceEndRoundDataPack, pack);
}
