#pragma semicolon 1
#include <sourcemod>
#include <sdktools>
#include <sdkhooks>

bool g_IsWindowsServer = false;

//global sdkcall handles
Handle g_hUpdatePlayerAppearance = INVALID_HANDLE;
Handle g_hAddAbility = INVALID_HANDLE;
Handle g_hRemoveAllAbilities = INVALID_HANDLE;
Handle g_hAddGadget = INVALID_HANDLE;
Handle g_hRemoveAllGadgets = INVALID_HANDLE;
Handle g_hGetPseudoNameForPlayerIndex = INVALID_HANDLE;
Handle g_hEndRound = INVALID_HANDLE;
Handle g_hEndRoundCall = INVALID_HANDLE;

//global offsets
int g_RoleOffset = -1;
int g_ZombieOffset = -1;
int g_KarmaOffset = -1;
int g_CorrectKillsOffset = -1;
int g_IncorrectKillsOffset = -1;
int g_KillCountOffset = -1;

void CreateSDKCall(Handle gameConfig, Handle& handleOut, const char name[64], SDKCallType callType, int iParamCount)
{
    StartPrepSDKCall(callType);
    if (!PrepSDKCall_SetFromConf(gameConfig, SDKConf_Signature, name))
        SetFailState("Failed to get signature of '%s' SDKCall!", name);

    for(int i = iParamCount; i > 0; i--)
        PrepSDKCall_AddParameter(SDKType_PlainOldData, SDKPass_ByValue);

    handleOut = EndPrepSDKCall();

    if (handleOut == INVALID_HANDLE)
        SetFailState("Failed to create '%s' SDKCall!", name);
}

void SDKSetup()
{
    Handle gameConfig = LoadGameConfigFile("tapi");
    if (gameConfig == null)
    {
        SetFailState("Failed to load gamedata file 'tapi.txt'");
    }
	
	if(GameConfGetOffset(gameConfig, "DetectPlatform") != 0)
	{
		PrintToServer("[TAPI] Windows Server Detected! Some features will be disabled!");
		g_IsWindowsServer = true;
	}
	
    CreateSDKCall(gameConfig, g_hUpdatePlayerAppearance, "CTreasonPlayer::UpdatePlayerAppearance", SDKCall_Player, 2);
    CreateSDKCall(gameConfig, g_hAddAbility, "CTreasonPlayer::AddAbility", SDKCall_Player, 1);
    CreateSDKCall(gameConfig, g_hRemoveAllAbilities, "CTreasonPlayer::RemoveAllAbilities", SDKCall_Player, 0);
    CreateSDKCall(gameConfig, g_hAddGadget, "CTreasonPlayer::AddGadget", SDKCall_Player, 1);
    CreateSDKCall(gameConfig, g_hRemoveAllGadgets, "CTreasonPlayer::RemoveAllGadgets", SDKCall_Player, 0);
    CreateSDKCall(gameConfig, g_hEndRoundCall, "CTreasonGameRules::SetWinningTeam", SDKCall_GameRules, 6);

	g_hEndRound = DHookCreateFromConf(gameConfig, "EndRound");
	if (g_hEndRound == INVALID_HANDLE)
        SetFailState("Failed to create detour 'EndRound'!");
	if (!DHookEnableDetour(g_hEndRound, false, Detour_EndRound))
        SetFailState("Failed to enable detour 'EndRound'!");

    SDKSetupOffsets(gameConfig);
	
	if(!g_IsWindowsServer)
		SDKSetupLinuxOnly(gameConfig);

    delete gameConfig;
}

void SDKSetupOffsets(Handle gameConfig)
{
	g_RoleOffset = GameConfGetOffset(gameConfig, "PlayerRole");
    if (g_RoleOffset == -1)
        SetFailState("Failed to find 'PlayerRole' offset in gamedata");
		
	g_ZombieOffset = GameConfGetOffset(gameConfig, "PlayerIsZombie");
    if (g_ZombieOffset == -1)
        SetFailState("Failed to find 'PlayerIsZombie' offset in gamedata");
		
    g_KarmaOffset = GameConfGetOffset(gameConfig, "PlayerKarma");
    if (g_KarmaOffset == -1)
        SetFailState("Failed to find 'PlayerKarma' offset in gamedata");

	g_CorrectKillsOffset = GameConfGetOffset(gameConfig, "PlayerCorrectKills");
    if (g_CorrectKillsOffset == -1)
        SetFailState("Failed to find 'PlayerCorrectKills' offset in gamedata");

	g_IncorrectKillsOffset = GameConfGetOffset(gameConfig, "PlayerIncorrectKills");
    if (g_IncorrectKillsOffset == -1)
        SetFailState("Failed to find 'PlayerIncorrectKills' offset in gamedata");

    g_KillCountOffset = GameConfGetOffset(gameConfig, "PlayerKillCount");
    if (g_KillCountOffset == -1)
        SetFailState("Failed to find 'PlayerKillCount' offset in gamedata");
}

void SDKSetupLinuxOnly(Handle gameConfig)
{
	g_hGetPseudoNameForPlayerIndex = DHookCreateFromConf(gameConfig, "GetPseudoNameForPlayerIndex");
	if (g_hGetPseudoNameForPlayerIndex == INVALID_HANDLE)
        SetFailState("Failed to create detour 'GetPseudoNameForPlayerIndex'!");
    if (!DHookEnableDetour(g_hGetPseudoNameForPlayerIndex, false, DetourGetPseudoNameForPlayerIndex))
        SetFailState("Failed to enable detour 'GetPseudoNameForPlayerIndex'!");
}

//detours
MRESReturn DetourGetPseudoNameForPlayerIndex(Address pThis, DHookReturn hReturn, DHookParam hParams)
{
    int client = hParams.Get(1);

    if (1 <= client <= MaxClients && g_HasPseudoOverride[client])
    {
        hReturn.Value = g_PseudoOverride[client];
        return MRES_Supercede;
    }

    return MRES_Ignored;
}
